pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
    id: root

    // Obtiene el estado del wifi (enabled, disabled)
    readonly property bool wifiEnabled: Networking.wifiEnabled

    // Busca todos los dispositivos de red y filtra por los que son de tipo wifi
    readonly property var wifiDevice: Networking.devices.values.find(
        d => d.type === DeviceType.Wifi
    ) ?? null

    // De los dispositivos wifi conocidos, obtiene al que se está conectado actualmente
    readonly property var active: wifiDevice
        ? (wifiDevice.networks.values.find(n => n.connected) ?? null)
        : null

    // Obtiene la fuerza de la señal del dispositivo wifi activo
    readonly property real signal: active ? active.signalStrength : 0

    // Lista limpia y ordenada lista para consumir en un Repeater/ListView
    readonly property var networks: {
        if (!wifiDevice || !wifiEnabled) return []

        return [...wifiDevice.networks.values]
            .filter(n => n.name && n.name.length > 0)
            .sort((a, b) => {
                if (a.connected !== b.connected) return a.connected ? -1 : 1
                if (a.known !== b.known) return a.known ? -1 : 1
                return b.signalStrength - a.signalStrength
            })
    }

    // Guardadas solo si están al alcance (aparecen en el escaneo con señal).
    readonly property var savedNetworks: networks.filter(n => n.known && !n.connected && n.signalStrength > 0)
    readonly property var availableNetworks: networks.filter(n => !n.known && !n.connected)

    // Banda y velocidad por SSID. Quickshell no las expone: salen de nmcli.
    //   { ssid: { band: "2.4 GHz", rate: 130 } }
    property var details: ({})
    property bool scanning: false

    // Red oculta: estado de la última conexión pedida con connectHidden().
    readonly property bool hiddenBusy: hiddenProcess.running
    property string hiddenError: ""
    signal hiddenConnected()

    // Primer dispositivo de red por cable (null si la máquina no tiene puerto ethernet).
    readonly property var wiredDevice: Networking.devices.values.find(
        d => d.type === DeviceType.Wired
    ) ?? null
    readonly property bool wiredConnected: wiredDevice ? wiredDevice.connected : false
    readonly property bool wiredHasLink: wiredDevice ? wiredDevice.hasLink : false
    // Mb/s según NetworkManager (0 si no se conoce).
    readonly property int wiredSpeed: wiredDevice ? wiredDevice.linkSpeed : 0

    // Icono para la barra colapsada. Con el cable conectado, ethernet tiene prioridad:
    // NetworkManager enruta el tráfico por el cable aunque el Wi-Fi siga conectado.
    readonly property string icon: {
        if (root.wiredConnected) return String.fromCodePoint(0xF0200)
        if (!root.wifiEnabled) return String.fromCodePoint(0xF05AA)
        if (!root.active) return String.fromCodePoint(0xF092D)
        return signalIcon(root.signal)
    }

    // Reutilizable tanto en la barra como en cada fila de WiFiView.qml
    function signalIcon(strength) {
        const tier = strength >= 0.75 ? 4
                   : strength >= 0.50 ? 3
                   : strength >= 0.25 ? 2
                   : 1
        return String.fromCodePoint(0xF091F + (tier - 1) * 3)
    }

    function toggleWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled
    }

    function setScanning(enabled) {
        scanning = enabled
        if (wifiDevice) wifiDevice.scannerEnabled = enabled
        if (enabled) refreshDetails()
    }

    function refreshDetails() {
        if (!detailsProcess.running) detailsProcess.running = true
    }

    function bandFor(network) {
        const info = network ? details[network.name] : null
        return info ? info.band : ""
    }

    function rateFor(network) {
        const info = network ? details[network.name] : null
        return info ? info.rate : 0
    }

    function securityLabel(network) {
        if (!network) return ""
        switch (network.security) {
        case WifiSecurityType.Open: return ""
        case WifiSecurityType.Sae:
        case WifiSecurityType.Wpa3SuiteB192: return "WPA3"
        case WifiSecurityType.Wpa2Psk: return "WPA2"
        case WifiSecurityType.WpaPsk: return "WPA"
        case WifiSecurityType.Wpa2Eap:
        case WifiSecurityType.WpaEap: return "Enterprise"
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep: return "WEP"
        default: return ""
        }
    }

    // nmcli -t escapa los ":" de los valores con una barra invertida: separa solo por los ":" sin escapar.
    function splitTerse(line) {
        const fields = []
        let current = ""
        for (let i = 0; i < line.length; i++) {
            const c = line[i]
            if (c === "\\" && i + 1 < line.length) { current += line[++i]; continue }
            if (c === ":") { fields.push(current); current = ""; continue }
            current += c
        }
        fields.push(current)
        return fields
    }

    function connectHidden(ssid, password) {
        connectBySsid(ssid, password, true)
    }

    // Conecta con nmcli por SSID, sin pasar por la lista de Quickshell (red oculta o que
    // aún no aparece en el escaneo, p. ej. leída de un QR). Comparte estado con la red
    // oculta: hiddenBusy, hiddenError y hiddenConnected(). Devuelve false si no se lanzó.
    function connectBySsid(ssid, password, hidden) {
        if (hiddenProcess.running || ssid.length === 0) return false
        hiddenError = ""
        const command = ["nmcli", "dev", "wifi", "connect", ssid]
        if (password.length > 0) command.push("password", password)
        if (hidden) command.push("hidden", "yes")
        hiddenProcess.command = command
        hiddenProcess.running = true
        return true
    }

    Process {
        id: detailsProcess
        command: ["nmcli", "-t", "-f", "SSID,FREQ,RATE", "dev", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {}
                for (const line of this.text.split("\n")) {
                    if (line === "") continue
                    const [ssid, freq, rate] = root.splitTerse(line)
                    if (!ssid || map[ssid]) continue
                    const mhz = parseInt(freq)
                    const band = mhz >= 5925 ? "6 GHz" : mhz >= 4900 ? "5 GHz" : mhz > 0 ? "2.4 GHz" : ""
                    map[ssid] = { band: band, rate: parseInt(rate) || 0 }
                }
                root.details = map
            }
        }
    }

    // Mientras el panel escanea, actualiza banda y velocidad cada pocos segundos.
    Timer {
        interval: 8000
        repeat: true
        running: root.scanning && root.wifiEnabled
        onTriggered: root.refreshDetails()
    }

    onActiveChanged: refreshDetails()

    Process {
        id: hiddenProcess
        stderr: StdioCollector { id: hiddenStderr }
        onExited: exitCode => {
            if (exitCode === 0) {
                root.hiddenConnected()
            } else {
                const detail = hiddenStderr.text.trim()
                root.hiddenError = detail !== "" ? detail.replace(/^Error:\s*/, "") : "nmcli: exit " + exitCode
            }
        }
    }

    function connect(network, password = "") {
        if (!network) return
        if (password.length > 0) {
            network.connectWithPsk(password)
        } else {
            network.connect()
        }
    }

    function disconnect() {
        if (active) active.disconnect()
    }

    function forget(network) {
        if (network && network.known) network.forget()
    }

    // Detecta si requiere contraseña/autenticación
    function isSecured(network) {
        return network && network.security !== WifiSecurityType.Open
    }

    // Fuerza un re-escaneo manual al pulsar un botón
    function rescan() {
        if (!wifiDevice) return
        wifiDevice.scannerEnabled = false
        wifiDevice.scannerEnabled = true
    }

    // Detecta si una red está en proceso de conexión y permite cancelarla
    function isConnecting(network) {
        return network && network.state === ConnectionState.Connecting
    }

    function cancelConnect(network) {
        if (isConnecting(network)) network.disconnect()
    }
}