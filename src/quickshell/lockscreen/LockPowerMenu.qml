pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import "../core"
import "../powermenu" as PowerMenuSlice

// Menú de energía de la lock screen: suspender, hibernar, reiniciar y apagar.
// Igual que LockStatus, es un compositor: importa el slice powermenu y reutiliza sus acciones;
// Lockscreen.qml solo lo coloca y lo abre/cierra.
Item {
    id: root
    implicitWidth: 299
    implicitHeight: content.implicitHeight + 32

    // Se emite tras ejecutar una opción para que la lock screen cierre el menú.
    signal closeRequested()

    function run(action: string): void {
        const service = PowerMenuSlice.PowerMenuService
        if (action === "suspend") service.suspend()
        else if (action === "hibernate") service.hibernate()
        else if (action === "reboot") service.reboot()
        else if (action === "poweroff") service.poweroff()
        root.closeRequested()
    }

    // Una fila. El resaltado (fondo y borde azul) es el estado hover.
    component MenuItem: Rectangle {
        id: item
        property string action
        property string icon
        property string label
        property color labelColor: Theme.text

        width: 267
        height: 56
        radius: 18
        color: mouse.containsMouse ? Theme.surfaceHigh : "transparent"
        border.width: 2
        border.color: mouse.containsMouse ? Theme.primary : "transparent"

        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }

        Image {
            id: itemIcon
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            source: Qt.resolvedUrl("../assets/icons/lockscreen/" + item.icon)
        }

        Text {
            anchors.left: itemIcon.right
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: item.label
            color: item.labelColor
            font.family: Theme.fontMono
            font.pixelSize: 16
            font.weight: Font.DemiBold
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.run(item.action)
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: 28
        color: Theme.surface
        border.color: Theme.border
        border.width: 2

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.65)
            shadowBlur: 1.0
            shadowVerticalOffset: 28
        }
    }

    Column {
        id: content
        x: 16
        y: 16
        spacing: 6

        MenuItem { action: "suspend"; icon: "lock_suspend.svg"; label: I18n.t("powermenu.suspend") }
        MenuItem { action: "hibernate"; icon: "lock_hibernate.svg"; label: I18n.t("powermenu.hibernate") }
        MenuItem { action: "reboot"; icon: "lock_reboot.svg"; label: I18n.t("powermenu.reboot") }

        Item {
            width: 267
            height: 9
            Rectangle {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 20
                height: 1
                color: Theme.border
            }
        }

        MenuItem {
            action: "poweroff"
            icon: "lock_poweroff.svg"
            label: I18n.t("powermenu.poweroff")
            labelColor: Theme.danger
        }
    }
}
