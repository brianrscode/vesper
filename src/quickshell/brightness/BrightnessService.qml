pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
// Quickshell.Io contiene Process (para ejecutar programas externos como brightnessctl).
import Quickshell.Io
import QtQuick
import "../core"
import "BrightnessLogic.js" as Logic

Singleton {
    // Identificador local para referirse a esta instancia dentro del archivo.
    id: root

    // Brillo por monitor. Quickshell no trae un servicio de brillo, así que se usan:
    //   - `brightnessctl` para la luz de fondo del panel interno (eDP/LVDS). Requiere estar en
    //     el grupo "video" o las reglas udev del paquete.
    //   - `ddcutil` (DDC/CI por I2C) para monitores externos. Requiere acceso a /dev/i2c-*
    //     (grupo "i2c" o ACL) y que el monitor tenga DDC/CI activado en su menú.
    // La lógica pura (parseo, cola de escrituras, mapa guardado) vive en BrightnessLogic.js.

    // Cuánto cambia el brillo con cada pulsación de las teclas de subir/bajar (5 puntos).
    readonly property real brightnessStep: 0.05

    // Brillo mínimo permitido. Se evita llegar a 0 porque en muchas pantallas
    // significa apagar la luz de fondo y quedarte con la pantalla negra.
    readonly property real minBrightness: 0.01

    // Brillo máximo permitido (1.0 es el 100 %).
    readonly property real maxBrightness: 1.0

    // Pantallas detectadas (ver Logic.buildDisplays):
    //   { name, kind: "backlight"|"ddc"|"none", device, ddcDisplay, bus, model, identity, available }
    // Solo se reemplaza cuando cambia de verdad (conectar/desconectar), así las vistas
    // no recrean sus sliders mientras se arrastran.
    property var displays: []

    // Brillo actual (0..1) de cada pantalla por nombre; las que aún no se leyeron no están.
    // Va aparte de `displays` para que cambiarlo no reconstruya las listas de la interfaz.
    property var levels: ({})

    // Pantalla que pidió el último atajo (solo se usa si el compositor no informa el foco).
    property string preferredName: ""

    // Pantalla a la que se refiere la API "de una sola pantalla" (barra, píldora, teclas):
    // la enfocada si tiene control de brillo; si no, la primera disponible.
    readonly property string targetName: Logic.pickTarget(displays,
        Compositor.focusedOutput !== "" ? Compositor.focusedOutput : preferredName)
    readonly property var target: displayByName(targetName)

    // API histórica (antes había un único dispositivo): se refiere a `targetName`.
    readonly property bool ready: levelOf(targetName) >= 0
    readonly property real brightness: ready ? levelOf(targetName) : 0
    readonly property int percent: Math.round(brightness * 100)

    readonly property string icon: iconFor(brightness, ready)

    // Último brillo usado por monitor (identidad -> porcentaje). Se carga de Settings
    // al arrancar y se guarda con retardo (ver saveTimer), no en cada movimiento.
    property var memory: ({})
    property bool started: false

    // Procesos por pantalla (nombre -> Channel). Lo llenan los propios Channel.
    property var channels: ({})

    // Reintentos de detección tras un cambio de pantallas (el DDC tarda en estar listo).
    property int detectRetries: 0
    property bool detecting: false
    property bool detectAgain: false

    function iconFor(level: real, known: bool): string {
        if (!known) return String.fromCodePoint(0xF00DF)
        const value = Math.round(level * 100)
        if (value < 34) return String.fromCodePoint(0xF00DE)
        if (value < 67) return String.fromCodePoint(0xF00DF)
        return String.fromCodePoint(0xF00E0)
    }

    function displayByName(name: string): var {
        for (let i = 0; i < root.displays.length; i++) {
            if (root.displays[i].name === name) return root.displays[i]
        }
        return null
    }

    // Nombre para mostrar: "Pantalla interna" para la luz de fondo, el modelo del
    // monitor (EDID) para DDC y, si no hay nada mejor, el conector.
    function labelFor(name: string): string {
        const display = displayByName(name)
        if (!display) return name
        if (display.kind === "backlight") return I18n.t("brightness.internalDisplay")
        return display.model !== "" ? display.model : display.name
    }

    // Por qué una pantalla no tiene control de brillo: los monitores externos necesitan
    // DDC/CI; un panel interno sin luz de fondo simplemente no lo ofrece.
    function unavailableReason(name: string): string {
        return Logic.isInternalConnector(name)
            ? I18n.t("brightness.noControl")
            : I18n.t("brightness.noDdc")
    }

    // Brillo 0..1 de una pantalla, o -1 si todavía no se conoce.
    function levelOf(name: string): real {
        const value = root.levels[name]
        return typeof value === "number" ? value : -1
    }

    // Establece el brillo (0..1) de la pantalla `name`. La interfaz cambia al instante y
    // el hardware se actualiza por la cola del Channel. `remember` guarda el valor como
    // "último brillo usado" de ese monitor.
    function setLevel(name: string, value: real, remember: bool): void {
        const display = displayByName(name)
        if (!display || !display.available) return

        const clamped = Math.min(root.maxBrightness, Math.max(root.minBrightness, value))
        // Redondeamos a 2 decimales para evitar errores de punto flotante acumulados.
        const rounded = Math.round(clamped * 100) / 100

        const next = Object.assign({}, root.levels)
        next[name] = rounded
        root.levels = next

        const channel = root.channels[name]
        if (channel) channel.write(rounded)

        if (remember) {
            root.memory = Logic.withSaved(root.memory, display.identity, Logic.toPercent(rounded))
            saveTimer.restart()
        }
    }

    // Suma `delta` al brillo de la pantalla `name` (o de la primera disponible).
    // Es lo que usan las teclas: BrightnessController pasa la pantalla enfocada.
    function changeBrightnessOn(name: string, delta: real): void {
        if (name !== "") root.preferredName = name
        const chosen = Logic.pickTarget(root.displays, name)
        const current = levelOf(chosen)
        if (current < 0) return
        setLevel(chosen, current + delta, true)
    }

    // API histórica: actúan sobre `targetName`.
    function setBrightness(value: real): void {
        setLevel(root.targetName, value, true)
    }

    function changeBrightness(delta: real): void {
        changeBrightnessOn(root.targetName, delta)
    }

    // Vuelve a leer el brillo real de todas las pantallas (por ejemplo al abrir el panel,
    // por si se cambió desde los botones del monitor).
    function refresh(): void {
        for (let i = 0; i < root.displays.length; i++) {
            const channel = root.channels[root.displays[i].name]
            if (channel) channel.read()
        }
    }

    // Llamado por un Channel al leer el hardware. La primera lectura de una pantalla que
    // acaba de aparecer aplica su "último brillo usado" si es distinto del actual.
    function levelRead(name: string, level: real, first: bool): void {
        const next = Object.assign({}, root.levels)
        next[name] = level
        root.levels = next

        if (!first) return
        const display = displayByName(name)
        if (!display) return
        const saved = root.memory[display.identity]
        if (typeof saved === "number" && saved !== Logic.toPercent(level))
            setLevel(name, saved / 100, false)
    }

    function detect(): void {
        if (root.detecting) {
            root.detectAgain = true
            return
        }
        root.detecting = true
        detectWatchdog.restart()
        backlightList.running = true
    }

    function finishDetection(): void {
        if (!root.detecting) return
        root.detecting = false
        detectWatchdog.stop()

        const screenNames = []
        for (let i = 0; i < Quickshell.screens.length; i++) {
            const screen = Quickshell.screens[i]
            if (screen && screen.name) screenNames.push(screen.name)
        }

        const next = Logic.buildDisplays(
            Logic.parseBrightnessctlList(backlightOut.text),
            Logic.parseDdcDetect(ddcOut.text),
            screenNames)

        if (Logic.displaysKey(next) !== Logic.displaysKey(root.displays)) {
            // Se olvida el brillo de las pantallas que ya no están.
            const kept = {}
            for (let i = 0; i < next.length; i++) {
                if (typeof root.levels[next[i].name] === "number")
                    kept[next[i].name] = root.levels[next[i].name]
            }
            root.levels = kept
            root.displays = next
        }

        if (root.detectAgain) {
            root.detectAgain = false
            detect()
            return
        }

        // Un monitor externo recién conectado puede tardar en responder por DDC/CI:
        // si alguna pantalla externa quedó sin control, se reintenta un par de veces.
        const missing = next.some(d => !d.available && !Logic.isInternalConnector(d.name))
        if (missing && root.detectRetries > 0) {
            root.detectRetries--
            retryTimer.restart()
        }
    }

    function start(): void {
        if (root.started || !Settings.ready) return
        root.started = true
        root.memory = Logic.parseSavedMap(Settings.displayBrightness)
        detect()
    }

    Component.onCompleted: start()

    Connections {
        target: Settings
        function onReadyChanged(): void { root.start() }
    }

    // Conectar/desconectar pantallas: se espera ~2 s a que el monitor responda por DDC/CI.
    Connections {
        target: Quickshell
        function onScreensChanged(): void {
            root.detectRetries = 2
            detectDebounce.restart()
        }
    }

    Timer {
        id: detectDebounce
        interval: 2000
        onTriggered: root.detect()
    }

    Timer {
        id: retryTimer
        interval: 3000
        onTriggered: root.detect()
    }

    // Por si algún programa no llega a arrancar (no instalado) y no avisa de su fin.
    Timer {
        id: detectWatchdog
        interval: 15000
        onTriggered: root.finishDetection()
    }

    // Guarda el "último brillo usado" un rato después de dejar de moverlo.
    Timer {
        id: saveTimer
        interval: 1500
        onTriggered: Settings.setValue("displayBrightness", Logic.serializeSavedMap(root.memory))
    }

    // Detección en dos pasos: primero la luz de fondo, luego los monitores DDC/CI.
    Process {
        id: backlightList
        command: ["brightnessctl", "-l", "-m", "-c", "backlight"]
        stdout: StdioCollector { id: backlightOut }
        onRunningChanged: if (!running && root.detecting) ddcDetect.running = true
    }

    Process {
        id: ddcDetect
        command: ["ddcutil", "detect", "--brief"]
        stdout: StdioCollector { id: ddcOut }
        onRunningChanged: if (!running) Qt.callLater(root.finishDetection)
    }

    // Un Channel por pantalla: lee y escribe su brillo. Las escrituras pasan por una cola de
    // tamaño 1 (Logic.requestWrite/finishWrite): nunca hay dos procesos a la vez contra el
    // mismo monitor, y al terminar uno se escribe solo el último valor pedido. Así, arrastrar
    // un slider sobre un monitor DDC (≈0,1–0,3 s por escritura) no acumula procesos.
    component Channel: QtObject {
        id: channel

        required property var modelData
        readonly property var display: modelData

        property bool busy: false
        property var pending: null
        // Máximo del VCP 10 que informa el monitor (casi siempre 100).
        property int ddcMax: 100
        property bool firstRead: true
        // Si hubo escrituras mientras se leía, la lectura ya no vale.
        property int writeSerial: 0
        property int readSerial: 0

        function apply(step: var): void {
            channel.busy = step.busy
            channel.pending = step.pending
            if (step.start !== null) {
                channel.writeSerial++
                writer.command = Logic.writeCommand(channel.display, step.start, channel.ddcMax)
                writer.running = true
            }
        }

        function write(value: real): void {
            if (!channel.display.available) return
            apply(Logic.requestWrite({ busy: channel.busy, pending: channel.pending }, value))
        }

        function writeFinished(): void {
            apply(Logic.finishWrite({ busy: channel.busy, pending: channel.pending }))
            // Sin nada pendiente, la luz de fondo se relee para sincronizar (es instantáneo).
            if (!channel.busy && channel.display.kind === "backlight") read()
        }

        function read(): void {
            if (!channel.display.available || channel.busy || reader.running) return
            channel.readSerial = channel.writeSerial
            reader.command = Logic.readCommand(channel.display)
            reader.running = true
        }

        function readFinished(): void {
            if (channel.busy || channel.readSerial !== channel.writeSerial) return
            let level = -1
            if (channel.display.kind === "backlight") {
                const info = Logic.parseBrightnessctlList(readerOut.text)[0]
                if (info) level = info.current / info.max
            } else {
                const vcp = Logic.parseGetVcp(readerOut.text)
                if (vcp) {
                    channel.ddcMax = vcp.max
                    level = vcp.current / vcp.max
                }
            }
            if (level < 0) return
            const first = channel.firstRead
            channel.firstRead = false
            root.levelRead(channel.display.name, level, first)
        }

        readonly property Process writer: Process {
            onRunningChanged: if (!running) Qt.callLater(channel.writeFinished)
        }

        readonly property Process reader: Process {
            stdout: StdioCollector { id: readerOut }
            onRunningChanged: if (!running) Qt.callLater(channel.readFinished)
        }

        Component.onCompleted: {
            root.channels[channel.display.name] = channel
            read()
        }

        Component.onDestruction: {
            if (root.channels[channel.display.name] === channel)
                delete root.channels[channel.display.name]
        }
    }

    Instantiator {
        model: root.displays
        delegate: Channel {}
    }
}
