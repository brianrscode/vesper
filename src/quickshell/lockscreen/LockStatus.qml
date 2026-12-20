import QtQuick
import "../battery" as BatterySlice
import "../network" as NetworkSlice

// Fila de estado de la lock screen: icono de Wi-Fi y batería con porcentaje.
// Junto con LockPowerMenu, es de las únicas piezas del slice que importan otros slices (son
// compositores, igual que bar/ y shell/); Lockscreen.qml solo las usa y no sabe qué contienen.
Row {
    spacing: 28

    NetworkSlice.NetworkIcon {
        anchors.verticalCenter: parent.verticalCenter
    }

    BatterySlice.BatteryStatus {
        anchors.verticalCenter: parent.verticalCenter
    }
}
