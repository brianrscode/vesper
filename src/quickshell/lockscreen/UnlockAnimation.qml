pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick

// Animación de desbloqueo con murciélagos (A = lock screen, B = escritorio).
//
//   1. Mientras `armed` (animación activada), ya existe una capa Overlay transparente por
//      pantalla (sin entrada), creada ANTES de bloquear: crear capas en el mismo momento
//      en que se bloquea la sesión hizo que niri desconectara a Vesper (pantalla roja).
//      Mientras la sesión está bloqueada la lista de pantallas no cambia, así no se crean
//      ni destruyen capas con la sesión bloqueada.
//   2. begin(): captura (grabToImage) la superficie de bloqueo de cada pantalla.
//   3. Cada capa muestra su captura; cuando todas están pintadas se pide desbloquear
//      (unlockRequested) UNA vez, así el cambio de lock a capa no se nota.
//   4. Con la sesión ya desbloqueada se reproduce la animación (cortina + enjambre).
//   5. Al terminar se liberan las capturas.
// Si algo falla, el Timer de respaldo desbloquea igual a los 1.5 s.
Scope {
    id: root

    // true mientras la animación está activada (no depende del bloqueo).
    property bool armed: false
    // Lo informa Lockscreen; congela la lista de pantallas mientras está bloqueada.
    property bool sessionLocked: false
    property var overlayScreens: []

    Binding {
        target: root
        property: "overlayScreens"
        value: Quickshell.screens
        when: !root.sessionLocked
        restoreMode: Binding.RestoreNone
    }
    readonly property int duration: 2000
    readonly property int fallbackMs: 1500
    property int batCount: 80
    property int seed: 1337

    // "idle" | "grabbing" | "painting" | "playing"
    property string phase: "idle"
    readonly property bool busy: root.phase !== "idle"
    readonly property bool waiting: root.phase === "grabbing" || root.phase === "painting"
    property real progress: 0

    // nombre de pantalla -> url de su captura
    property var shots: ({})
    // Mantiene vivos los ItemGrabResult: su url solo vale mientras el objeto exista.
    property var grabResults: []
    property var paintedScreens: ({})
    // Invalida callbacks de capturas de un intento anterior.
    property int generation: 0

    signal unlockRequested()

    // `items`: nombre de pantalla -> Item a capturar. Devuelve false si no hay nada que
    // capturar; en ese caso quien llama debe desbloquear directamente.
    function begin(items: var): bool {
        if (root.busy) return true
        const names = Object.keys(items)
        if (names.length === 0) return false

        root.generation++
        const generation = root.generation
        const urls = {}
        const results = []
        let pending = names.length
        let synchronous = true
        root.phase = "grabbing"
        // El respaldo arranca ya: si algo falla durante las capturas, igual se desbloquea.
        fallback.restart()

        const done = () => {
            if (generation !== root.generation || --pending > 0) return
            if (Object.keys(urls).length === 0) {
                // Sin ninguna captura: si aún estamos dentro de begin() desbloquea quien
                // llama (devolvemos false); si no, se desbloquea desde aquí.
                if (synchronous) root.finish()
                else root.abort()
                return
            }
            root.grabResults = results
            root.shots = urls
            root.phase = "painting"
        }

        for (const name of names) {
            const requested = items[name].grabToImage(result => {
                if (generation === root.generation) {
                    results.push(result)
                    urls[name] = result.url
                }
                done()
            })
            if (!requested) done()
        }
        synchronous = false
        if (root.phase === "idle") return false
        return true
    }

    function markPainted(name: string): void {
        if (root.phase !== "painting") return
        const next = Object.assign({}, root.paintedScreens)
        next[name] = true
        root.paintedScreens = next
        for (const screenName of Object.keys(root.shots))
            if (!next[screenName]) return
        root.play()
    }

    function play(): void {
        fallback.stop()
        root.phase = "playing"
        root.unlockRequested()
        progressAnimation.restart()
    }

    // Termina ya; si la sesión seguía bloqueada esperando, la desbloquea.
    function abort(): void {
        const wasWaiting = root.waiting
        root.finish()
        if (wasWaiting) root.unlockRequested()
    }

    // Termina sin desbloquear (por ejemplo, si se vuelve a bloquear a mitad).
    function finish(): void {
        root.generation++
        progressAnimation.stop()
        fallback.stop()
        root.phase = "idle"
        root.progress = 0
        root.shots = ({})
        root.paintedScreens = ({})
        root.grabResults = []
    }

    NumberAnimation {
        id: progressAnimation
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: root.duration
        onFinished: root.finish()
    }

    // Respaldo: un fallo nunca deja al usuario bloqueado.
    Timer {
        id: fallback
        interval: root.fallbackMs
        onTriggered: {
            if (root.phase === "painting") root.play()
            else if (root.waiting) root.abort()
        }
    }

    // Si cambian las pantallas a mitad, se corta la animación.
    Connections {
        target: Quickshell

        function onScreensChanged(): void {
            if (root.busy) root.abort()
        }
    }

    Variants {
        model: root.armed || root.busy ? root.overlayScreens : []

        PanelWindow {
            id: overlay

            required property ShellScreen modelData
            screen: modelData

            WlrLayershell.namespace: "vesper-unlock"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            focusable: false
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            // Sin región de entrada: nunca roba clics ni teclado.
            mask: Region {}

            UnlockOverlay {
                anchors.fill: parent
                shotSource: root.shots[overlay.modelData.name] || ""
                progress: root.progress
                running: root.phase === "playing"
                durationMs: root.duration
                seed: root.seed
                batCount: root.batCount
                onPainted: root.markPainted(overlay.modelData.name)
            }
        }
    }
}
