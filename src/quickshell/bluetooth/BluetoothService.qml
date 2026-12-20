pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../core"

Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter

    readonly property bool enabled: Boolean(adapter && adapter.enabled)
    readonly property bool discovering: Boolean(adapter && adapter.discovering)
    property int revision: 0
    property var pendingPairDevice: null
    property string deviceName: ""
    property string deviceIcon: "󰂯"

    readonly property bool connected: deviceName !== ""
    readonly property string icon: enabled ? deviceIcon : "󰂲"

    function iconFor(device) {
        if (!device) return "󰂯"

        const type = String(device.icon || "").toLowerCase()
        const name = String(device.name || device.deviceName || "").toLowerCase()
        if (type.includes("headset") || type.includes("headphone")
                || name.includes("headphone") || name.includes("buds"))
            return "󰋋"
        if (type.includes("audio") || type.includes("speaker")) return "󰓃"
        if (type.includes("phone") || name.includes("phone")) return "󰏲"
        if (type.includes("mouse") || name.includes("mouse")) return "󰍽"
        if (type.includes("keyboard") || name.includes("keyboard")) return "󰌌"
        if (type.includes("game") || type.includes("joystick") || name.includes("controller"))
            return "󰊗"
        return "󰂯"
    }

    // Tipo de dispositivo según el icono que reporta BlueZ (audio-headset, input-mouse...).
    function kindOf(device): string {
        const type = String(device ? device.icon || "" : "").toLowerCase()
        const name = String(device ? device.name || device.deviceName || "" : "").toLowerCase()
        if (type.includes("headset") || type.includes("headphone") || name.includes("buds")) return "headphones"
        if (type.includes("audio") || type.includes("speaker")) return "speaker"
        if (type.includes("mouse")) return "mouse"
        if (type.includes("keyboard")) return "keyboard"
        if (type.includes("gaming") || type.includes("joystick")) return "gamepad"
        if (type.includes("phone")) return "phone"
        if (type.includes("computer")) return "computer"
        return "generic"
    }

    function typeLabel(device): string {
        const kind = kindOf(device)
        return I18n.t("bluetooth.type" + kind.charAt(0).toUpperCase() + kind.slice(1))
    }

    // Icono SVG del chip; "" si el diseño no tiene icono para ese tipo (se usa typeGlyph).
    function typeIcon(device, active: bool): string {
        const kind = kindOf(device)
        if (kind === "headphones") return "bluetooth/" + (active ? "panel_headphones_active.svg" : "panel_headphones.svg")
        if (active) return ""
        if (kind === "speaker") return "bluetooth/panel_speaker.svg"
        if (kind === "mouse") return "bluetooth/panel_mouse.svg"
        if (kind === "gamepad") return "bluetooth/panel_gamepad.svg"
        return ""
    }

    function typeGlyph(device): string {
        return iconFor(device)
    }

    function setDiscovering(enabled: bool): void {
        if (adapter && adapter.enabled) adapter.discovering = enabled
    }

    readonly property var devices: {
        root.revision;
        const model = root.adapter ? root.adapter.devices : null;
        return model ? [...model.values] : [];
    }
    readonly property var connectedDevices: root.devices.filter(device => device.connected)
    readonly property var pairedDevices: root.devices.filter(device => device.paired && !device.connected)
    readonly property var availableDevices: root.devices.filter(device => !device.paired && !device.connected)

    function refresh() {
        revision++;
        deviceName = "";
        deviceIcon = "󰂯";
        if (!adapter || !adapter.enabled) return;

        const devices = adapter.devices ? (adapter.devices.values || adapter.devices) : [];
        for (const device of devices) {
            if (!device || !device.connected) continue;

            const name = String(device.name || device.deviceName || device.address || "Bluetooth");
            deviceName = name;
            deviceIcon = root.iconFor(device);
            return;
        }
    }

    function toggle() {
        if (adapter) adapter.enabled = !adapter.enabled
    }

    function toggleDiscovery() {
        if (adapter && adapter.enabled) adapter.discovering = !adapter.discovering
    }

    function connect(device) {
        if (!device || !adapter || !adapter.enabled) return
        if (!device.paired) {
            pendingPairDevice = device
            device.pair()
        } else {
            device.connect()
        }
    }

    function disconnect(device) {
        if (device && device.connected) device.disconnect()
    }

    function cancelPair(device) {
        if (device && device.pairing) device.cancelPair()
    }

    function forget(device) {
        if (device && device.paired) device.forget()
    }

    Connections {
        target: Bluetooth
        ignoreUnknownSignals: true
        function onDefaultAdapterChanged() { root.refresh(); }
    }

    Connections {
        target: root.adapter
        ignoreUnknownSignals: true
        function onEnabledChanged() { root.refresh(); }
        function onDevicesChanged() { root.refresh(); }
    }

    Instantiator {
        model: root.adapter ? root.adapter.devices : null
        onObjectAdded: root.refresh()
        onObjectRemoved: root.refresh()
        delegate: QtObject {
            required property var modelData
            property var device: modelData

            property Connections deviceConnections: Connections {
                target: device
                ignoreUnknownSignals: true
                function onConnectedChanged() { root.refresh(); }
                function onPairedChanged() {
                    root.refresh()
                    if (root.pendingPairDevice === device && device.paired) {
                        root.pendingPairDevice = null
                        device.connect()
                    }
                }
                function onPairingChanged() { root.refresh(); }
                function onNameChanged() { root.refresh(); }
                function onDeviceNameChanged() { root.refresh(); }
                function onIconChanged() { root.refresh(); }
            }
        }
    }

    Component.onCompleted: refresh()
}
