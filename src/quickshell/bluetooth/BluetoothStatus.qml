import QtQuick
import "../core"

Item {
    id: root
    visible: true
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Mode.toggle("bluetooth")
    }

    Row {
        id: content
        spacing: 6

        property string label: {
            if (!BluetoothService.enabled) return I18n.t("bluetooth.off")
            if (!BluetoothService.connected) return I18n.t("bluetooth.name")
            return BluetoothService.deviceName
        }

        Text {
            text: BluetoothService.icon
            // color: BluetoothService.connected ? Theme.primary : Theme.subtext
            color: BluetoothService.enabled ? Theme.primary : Theme.subtext
            font.family: Theme.fontMono
            font.pixelSize: 15
            anchors.verticalCenter: parent.verticalCenter
        }

        // Text {
        //     text: BluetoothService.connected ? parent.label : ""
        //     color: Theme.subtext
        //     font.family: Theme.fontMono
        //     font.pixelSize: 11
        //     anchors.verticalCenter: parent.verticalCenter
        // }
    }
}
