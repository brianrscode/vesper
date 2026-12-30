pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Estado de "qué se muestra en la isla": un nombre de modo y la pantalla donde se muestra.
// No conoce ningún modo concreto: shell/ registra los que existen con `register()` y los
// slices piden mostrarlos por nombre (`Mode.show("volume")`).
QtObject {
    id: root

    // Modo en reposo: solo se ve la barra.
    readonly property string idle: "bar"

    property string current: idle
    property var targetScreen: null

    // Modos registrados: nombre -> configuración. Aquí solo se lee `autoClose` (ms, 0 = no se
    // cierra solo); el resto de la configuración es de shell/.
    property var modes: ({})

    // Se emite cuando un indicador (volumen, brillo) debe mostrarse flotando porque la
    // pantalla tiene una aplicación en pantalla completa que tapa la isla. Lo escucha
    // el slice osd/; core no sabe quién lo dibuja.
    signal floatingIndicatorRequested(string name, var screen)

    property Timer autoCloseTimer: Timer {
        repeat: false
        onTriggered: root.close()
    }

    property IpcHandler ipc: IpcHandler {
        target: "mode"

        function toggle(name: string): void {
            root.toggle(name)
        }

        function close(): void {
            root.close()
        }
    }

    function register(registry: var): void {
        root.modes = registry
    }

    function isKnown(name: string): bool {
        return Object.prototype.hasOwnProperty.call(root.modes, name)
    }

    function autoCloseFor(name: string): int {
        return isKnown(name) ? (root.modes[name].autoClose || 0) : 0
    }

    function screenFor(screen: var): var {
        if (screen) return screen

        const focusedName = Compositor.focusedOutput

        if (focusedName !== "") {
            for (let index = 0; index < Quickshell.screens.length; index++) {
                const candidate = Quickshell.screens[index]
                if (candidate && candidate.name === focusedName)
                    return candidate
            }
        }

        return Quickshell.cursorScreen
            || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
    }

    // Muestra un modo en `screen` (o en la pantalla con foco si se omite).
    function show(name: string, screen: var): void {
        if (!isKnown(name)) {
            console.warn("Mode: modo desconocido '" + name + "' (¿falta registrarlo en shell/ModeRegistry.qml?)")
            return
        }

        root.current = name
        root.targetScreen = screenFor(screen)

        const ms = autoCloseFor(name)
        if (ms > 0) {
            root.autoCloseTimer.interval = ms
            root.autoCloseTimer.restart()
        } else {
            root.autoCloseTimer.stop()
        }
    }

    // Muestra un indicador breve (volumen, brillo) donde se pueda ver. Se decide en cada
    // llamada (cada pulsación de tecla): si la pantalla con foco está en pantalla completa,
    // se pide el indicador flotante y la isla no cambia; si no, se muestra en la isla.
    function showIndicator(name: string): void {
        const screen = screenFor()
        if (Fullscreen.on(screen)) {
            root.floatingIndicatorRequested(name, screen)
            return
        }
        root.show(name, screen)
    }

    // Igual que show, pero si ese modo ya está visible en esa pantalla, lo cierra.
    function toggle(name: string): void {
        const screen = screenFor()
        if (root.current === name && root.targetScreen === screen) {
            root.close()
            return
        }
        root.show(name, screen)
    }

    // Reinicia el cierre automático mientras el usuario interactúa con el modo actual.
    function touch(): void {
        if (autoCloseFor(root.current) > 0)
            root.autoCloseTimer.restart()
    }

    function close(): void {
        root.autoCloseTimer.stop()
        root.current = root.idle
        root.targetScreen = null
    }
}
