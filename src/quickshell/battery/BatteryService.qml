pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool available: Boolean(device && device.ready && device.isLaptopBattery)
    readonly property int percentage: available ? Math.round(device.percentage * 100) : 0
    readonly property bool charging: available && (device.state === UPowerDeviceState.Charging
        || device.state === UPowerDeviceState.FullyCharged)
    readonly property string state: !available ? "Unavailable"
        : (device.state === UPowerDeviceState.FullyCharged ? "Full"
        : (device.state === UPowerDeviceState.Charging ? "Charging" : "Discharging"))

    readonly property string icon: {
        if (root.charging) return String.fromCodePoint(0xF0084);
        if (root.percentage >= 100) return String.fromCodePoint(0xF0079);
        if (root.percentage < 10) return String.fromCodePoint(0xF0083);

        // Retorna el icono con el nivel de batería proporcional al nivel nivel de batería del dispositivo
        return String.fromCodePoint(0xF007A + (Math.floor(root.percentage / 10) - 1));
    }
}
