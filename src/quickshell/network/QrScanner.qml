import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../core"
import "WifiQrLogic.js" as WifiQrLogic

// Vista en vivo de la cámara que busca códigos QR de Wi-Fi. Mientras existe y `paused`
// es false, cada ~500 ms guarda un fotograma y lo decodifica con zbarimg (paquete zbar).
// La cámara solo está abierta mientras este componente existe: el panel lo carga con la
// página del escáner y al cerrarla se destruye, liberando la cámara y borrando el fotograma.
Item {
    id: root

    // Pausa la decodificación (la imagen sigue en vivo), p. ej. mientras se conecta.
    property bool paused: false
    // Mensaje legible si no hay cámara, falla o falta zbarimg ("" = todo bien).
    property string errorText: ""

    // info = { ssid, password, security, hidden } de WifiQrLogic.parseWifiQr.
    signal detected(var info)
    // Se leyó un código, pero no es de una red Wi-Fi.
    signal invalid()

    readonly property string frameDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/vesper"
    readonly property string framePath: frameDir + "/qr-frame.png"
    readonly property bool hasCamera: devices.videoInputs.length > 0
    property bool dirReady: false
    property bool decoding: false
    property bool decodeStarted: false

    function fail(message: string): void {
        if (root.errorText === "") root.errorText = message
    }

    function grabFrame(): void {
        if (root.decoding) return
        root.decoding = true
        const requested = output.grabToImage(result => {
            if (!root.canDecode() || !result.saveToFile(root.framePath)) {
                root.decoding = false
                return
            }
            root.decodeStarted = false
            decoder.running = true
        })
        if (!requested) root.decoding = false
    }

    function canDecode(): bool {
        return !root.paused && root.errorText === "" && camera.active
    }

    function handleDecoded(text: string): void {
        // Con varios códigos en la imagen, zbarimg pone uno por línea.
        let info = WifiQrLogic.parseWifiQr(text)
        if (!info) {
            for (const line of text.split("\n")) {
                info = WifiQrLogic.parseWifiQr(line)
                if (info) break
            }
        }
        if (info) root.detected(info)
        else root.invalid()
    }

    Component.onCompleted: {
        if (!root.hasCamera) root.fail(I18n.t("network.qrNoCamera"))
        mkdirProcess.running = true
    }

    Component.onDestruction: {
        camera.active = false
        Quickshell.execDetached(["rm", "-f", root.framePath])
    }

    MediaDevices { id: devices }

    CaptureSession {
        camera: Camera {
            id: camera
            active: root.hasCamera && root.errorText === ""
            onErrorOccurred: (error, errorString) => root.fail(I18n.t("network.qrCameraError"))
        }
        videoOutput: output
    }

    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }

    Timer {
        interval: 500
        repeat: true
        running: root.dirReady && root.canDecode()
        onTriggered: root.grabFrame()
    }

    Process {
        id: mkdirProcess
        command: ["mkdir", "-p", root.frameDir]
        onExited: exitCode => {
            if (exitCode === 0) root.dirReady = true
            else root.fail(I18n.t("network.qrCameraError"))
        }
    }

    // Solo códigos QR: evita falsos positivos de códigos de barras en el ruido de la imagen.
    // Salida 0 = código leído, 4 = ninguno en el fotograma.
    Process {
        id: decoder
        command: ["zbarimg", "--quiet", "--raw", "-Sdisable", "-Sqrcode.enable", root.framePath]
        stdout: StdioCollector { id: decoderOutput }
        onStarted: root.decodeStarted = true
        onExited: exitCode => {
            root.decoding = false
            if (exitCode !== 0 || !root.canDecode()) return
            const text = decoderOutput.text.trim()
            if (text !== "") root.handleDecoded(text)
        }
        // Si no llega a arrancar (zbarimg no instalado), no habrá `exited`.
        onRunningChanged: {
            if (running || root.decodeStarted) return
            root.decoding = false
            root.fail(I18n.t("network.qrMissingTool"))
        }
    }
}
