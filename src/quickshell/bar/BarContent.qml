import QtQuick
import "../clock" as ClockSlice
import "../workspaces" as WorkspaceSlice
import "../network" as NetworkSlice
import "../bluetooth" as BluetoothSlice
import "../battery" as BatterySlice
import "../tray" as TraySlice
import "../media" as MediaSlice
import "../audio" as AudioSlice
import "../core"
import "../components"

Item {
    id: root

    property var screen: null
    property bool isModeTarget: false
    readonly property Item inputRegion: wingShape

    readonly property real wingWidth: 110
    readonly property real barTop: 10
    readonly property real barBottom: 50
    // Silueta de murciélago de la barra (alas incluidas). La figura vive en
    // components/ para que el OSD de pantalla completa la reutilice a escala.
    BatWingShape {
        id: wingShape
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 70
        wingWidth: root.wingWidth
        opacity: root.isModeTarget ? 0 : 1

        Behavior on opacity {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutBack
            }
        }
    }

    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.wingWidth + 10
        anchors.rightMargin: root.wingWidth + 10
        y: root.barTop
        height: root.barBottom - root.barTop
        enabled: !root.isModeTarget
        opacity: root.isModeTarget ? 0 : 1

        Behavior on opacity {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutBack
            }
        }

        WorkspaceSlice.Workspaces {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            outputName: root.screen ? root.screen.name : ""
        }

        MediaSlice.MediaStatus {
            anchors.right: centerRow.left
            anchors.rightMargin: 40
            anchors.verticalCenter: parent.verticalCenter
            screen: root.screen
        }

        Row {
            id: centerRow
            anchors.centerIn: parent
            spacing: 25

            ClockSlice.ClockWidget {
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            TraySlice.TrayStatus {
                anchors.verticalCenter: parent.verticalCenter
            }
            AudioSlice.AudioStatus {
                screen: root.screen
            }
            NetworkSlice.NetworkStatus {
                screen: root.screen
            }
            BluetoothSlice.BluetoothStatus {}
            BatterySlice.BatteryStatus {}
        }
    }
}
