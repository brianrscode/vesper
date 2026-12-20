pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Bluetooth
import QtQuick
import "../core"

Singleton {
    // Identificador local para referirse a esta instancia dentro del archivo.
    id: root

    // Guarda el sink de audio de salida predeterminado que expone Pipewire.
    // Un sink en PipeWire es un destino de audio: por ejemplo, bocinas, auriculares o una salida HDMI.
    property var sink: Pipewire.defaultAudioSink

    // Cuánto cambia el volumen con cada pulsación de las teclas de subir/bajar.
    // 0.05 equivale a 5 puntos porcentuales, porque PipeWire usa una escala de 0.0 a 1.0.
    readonly property real volumeStep: 0.05

    // Volumen máximo permitido. 1.0 es el 100 %; si quisieras permitir sobreamplificación,
    // podrías subirlo a 1.5 (150 %), aunque puede distorsionar el sonido.
    // Al ser pública, un slider puede usarla directamente como su valor máximo (to: AudioService.maxVolume).
    readonly property real maxVolume: 1.0

    // Indica si el sink existe y está listo para consultar sus datos de audio.
    readonly property bool ready: sink && sink.ready
    // Informa si la salida predeterminada está silenciada; evita leerla si no está lista.
    readonly property bool muted: ready && sink.audio.muted
    // Convierte el volumen normalizado de PipeWire (0.0–1.0) a porcentaje entero.
    readonly property int vol: ready ? Math.round(sink.audio.volume * 100) : 0

    // Volumen en la escala original de PipeWire (0.0–1.0), sin redondear.
    // Es el valor ideal para enlazar a un slider: al ser reactivo, el slider se mueve
    // solo cuando el volumen cambia desde otro lado (teclas, otra app, etc.).
    // Usamos esta escala (y no "vol") para evitar conversiones y saltos mientras se arrastra.
    readonly property real volumeNormalized: ready ? sink.audio.volume : 0

    readonly property string icon: {
        if (!ready) return String.fromCodePoint(0xF0581)
        if (muted) return "󰖁"

        if (vol === 0) return String.fromCodePoint(0xF0581)
        if (vol < 34) return String.fromCodePoint(0xF057F)
        if (vol < 67) return String.fromCodePoint(0xF0580)

        return String.fromCodePoint(0xF057E)
    }

    // Establece el volumen a un valor absoluto (0.0–1.0). Es la función que llamaría un slider.
    // Aquí vive toda la lógica de límites, para que el resto del código no la repita.
    function setVolume(value: real): void {
        // Si no hay sink listo, no hay nada que modificar: salimos para evitar errores.
        if (!ready) return

        // Limita el valor al rango [0, maxVolume].
        // Math.max evita bajar de 0 y Math.min evita pasar del máximo.
        const clamped = Math.min(root.maxVolume, Math.max(0, value))

        // Redondeamos a 2 decimales para evitar que los errores de punto flotante
        // (como 0.15000000000000002) se acumulen tras muchas pulsaciones.
        sink.audio.volume = Math.round(clamped * 100) / 100
    }

    // Cambia el volumen sumando "delta" al valor actual (positivo sube, negativo baja).
    // Ahora solo calcula el nuevo valor y delega en setVolume, que se encarga de los límites.
    function changeVolume(delta: real): void {
        if (!ready) return

        setVolume(sink.audio.volume + delta)
    }

    // Establece el silencio a un estado concreto (true = silenciado, false = con sonido).
    // A diferencia de alternar, un setter explícito es más predecible para la interfaz:
    // un botón o un slider pueden pedir "silenciar" o "activar" sin importar el estado previo.
    function setMuted(value: bool): void {
        // Sin sink listo no se puede escribir en sink.audio.
        if (!ready) return

        sink.audio.muted = value
    }

    // ── Entrada (micrófono predeterminado) ──
    property var source: Pipewire.defaultAudioSource
    readonly property bool inputReady: source && source.ready
    readonly property bool inputMuted: inputReady && source.audio.muted
    readonly property real inputVolume: inputReady ? source.audio.volume : 0

    function setInputVolume(value: real): void {
        if (!inputReady) return
        source.audio.volume = Math.round(Math.min(root.maxVolume, Math.max(0, value)) * 100) / 100
    }

    function setInputMuted(value: bool): void {
        if (!inputReady) return
        source.audio.muted = value
    }

    // ── Dispositivos ──
    // Nodos de audio que no son streams de aplicaciones: tarjetas, HDMI, Bluetooth, USB.
    readonly property var devices: Pipewire.nodes.values.filter(node => node.audio && !node.isStream)
    readonly property var outputs: devices.filter(node => node.isSink)
    readonly property var inputs: devices.filter(node => !node.isSink)

    // Cambia el dispositivo predeterminado (WirePlumber lo recuerda).
    function setDefaultOutput(node: var): void {
        Pipewire.preferredDefaultAudioSink = node
    }

    function setDefaultInput(node: var): void {
        Pipewire.preferredDefaultAudioSource = node
    }

    // Título, subtítulo y tipo de icono ("speaker", "headphones", "monitor", "mic") de un dispositivo.
    function deviceInfo(node: var): var {
        const props = node && node.properties ? node.properties : {}
        const api = props["device.api"] || ""
        const formFactor = props["device.form-factor"] || ""
        const fallbackName = node ? (node.description || node.nickname || node.name) : ""

        if (api === "bluez5") {
            const profile = props["api.bluez5.profile"] || ""
            const parts = ["Bluetooth"]
            if (profile.indexOf("a2dp") === 0) parts.push("A2DP")
            else if (profile !== "") parts.push(I18n.t("audio.hfp"))
            const battery = bluetoothBattery(props["api.bluez5.address"] || "")
            if (battery >= 0) parts.push(battery + " %")
            return { title: fallbackName, subtitle: parts.join(" · "), kind: "headphones" }
        }

        const name = String(node ? node.name : "").toLowerCase()
        if (name.indexOf("hdmi") >= 0 || name.indexOf("iec958") >= 0)
            return { title: node.nickname || fallbackName, subtitle: I18n.t("audio.hdmi"), kind: "monitor" }

        const headset = formFactor === "headphone" || formFactor === "headset"
        const kind = headset ? "headphones" : (node && node.isSink ? "speaker" : "mic")

        if (props["device.bus"] === "pci") {
            const title = node.isSink ? I18n.t("audio.speakers") : I18n.t("audio.internalMic")
            const profile = props["device.profile.description"] || ""
            return {
                title: title,
                subtitle: I18n.t("audio.builtin") + (profile !== "" ? " · " + profile : ""),
                kind: kind
            }
        }

        if (props["device.bus"] === "usb")
            return { title: fallbackName, subtitle: "USB", kind: kind }

        return { title: fallbackName, subtitle: "", kind: kind }
    }

    // Batería (0–100) del dispositivo Bluetooth con esa dirección, o -1 si no se conoce.
    function bluetoothBattery(address: string): int {
        if (address === "") return -1
        const target = address.toUpperCase()
        const device = Bluetooth.devices.values.find(item => item.address.toUpperCase() === target)
        return device && device.batteryAvailable ? Math.round(device.battery * 100) : -1
    }

    // ── Volumen por aplicación ──
    // Streams conectados al sink predeterminado (lo que está sonando ahora).
    PwNodeLinkTracker {
        id: sinkLinks
        node: root.sink
    }

    readonly property var streams: sinkLinks.linkGroups
        .map(group => group.source)
        .filter(node => node && node.isStream && node.audio)

    function streamName(node: var): string {
        if (!node) return ""
        const props = node.properties || {}
        return props["application.name"] || node.description || node.name
    }

    function setStreamVolume(node: var, value: real): void {
        if (!node || !node.ready) return
        node.audio.muted = false
        node.audio.volume = Math.round(Math.min(root.maxVolume, Math.max(0, value)) * 100) / 100
    }

    function openMixer(): void {
        Quickshell.execDetached(["pavucontrol"])
    }

    // PwObjectTracker pertenece a Quickshell.Services.Pipewire y sigue el ciclo de vida
    // de los nodos para que Quickshell mantenga actualizado el acceso a ellos.
    // También es lo que permite leer sus propiedades y escribir en node.audio (volumen y mute).
    PwObjectTracker {
        objects: [root.sink, root.source].concat(root.devices, root.streams)
    }
}
