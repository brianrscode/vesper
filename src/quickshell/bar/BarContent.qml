import QtQuick
import QtQuick.Shapes
import "../clock" as ClockSlice
import "../workspaces" as WorkspaceSlice
import "../network" as NetworkSlice
import "../bluetooth" as BluetoothSlice
import "../battery" as BatterySlice
import "../tray" as TraySlice
import "../media" as MediaSlice
import "../audio" as AudioSlice
import "../core"

Item {
    id: root

    property var screen: null
    property bool isModeTarget: false
    readonly property Item inputRegion: wingShape

    readonly property real wingWidth: 110
    readonly property real barTop: 10
    readonly property real barBottom: 50
    readonly property string batBarPath: `
        M ${wingWidth} ${barTop}

        C ${wingWidth * 0.8} ${barTop + 1},
          ${wingWidth * 0.85} 10,
          ${wingWidth * 0.70} 1

        C ${wingWidth * 0.40} 1,
          ${wingWidth * 0.10} 15,
          15 40

        Q ${wingWidth * 0.28} 30, ${wingWidth * 0.28} 50

        Q ${wingWidth * 0.40} 30, ${wingWidth * 0.46} 55

        Q ${wingWidth * 0.60} 30, ${wingWidth * 0.65} 60

        Q ${wingWidth * 0.77} 30, ${wingWidth} ${barBottom}

        L ${width - wingWidth} ${barBottom}

        Q ${width - wingWidth * 0.77} 30, ${width - wingWidth * 0.65} 60

        Q ${width - wingWidth * 0.60} 30, ${width - wingWidth * 0.46} 55

        Q ${width - wingWidth * 0.40} 30, ${width - wingWidth * 0.28} 50

        Q ${width - wingWidth * 0.28} 30, ${width - 15} 40

        C ${width - wingWidth * 0.10} 15,
          ${width - wingWidth * 0.40} 1,
          ${width - wingWidth * 0.70} 2

        C ${width - wingWidth * 0.85} 10,
          ${width - wingWidth * 0.8} ${barTop + 1},
          ${width - wingWidth} ${barTop}

        Z
    `

    Shape {
        id: wingShape
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 70
        opacity: root.isModeTarget ? 0 : 1
        layer.enabled: true
        layer.samples: 4

        Behavior on opacity {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutBack
            }
        }

        ShapePath {
            fillColor: Theme.base
            strokeColor: Theme.border
            strokeWidth: 2
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: root.batBarPath
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: "#1d1d29"
            strokeWidth: 1.5
            capStyle: ShapePath.RoundCap

            PathSvg {
                path: `
                    M ${root.wingWidth * 0.70} 2
                    Q ${root.wingWidth * 0.38} 15, 15 39

                    M ${root.wingWidth * 0.70} 2
                    Q ${root.wingWidth * 0.40} 22, ${root.wingWidth * 0.27} 50

                    M ${root.wingWidth * 0.70} 2
                    Q ${root.wingWidth * 0.58} 20, ${root.wingWidth * 0.45} 55

                    M ${root.wingWidth * 0.70} 2
                    Q ${root.wingWidth * 0.68} 28, ${root.wingWidth * 0.65} 60

                    M ${root.width - root.wingWidth * 0.70} 2
                    Q ${root.width - root.wingWidth * 0.38} 15, ${root.width - 15} 39

                    M ${root.width - root.wingWidth * 0.70} 2
                    Q ${root.width - root.wingWidth * 0.40} 22, ${root.width - root.wingWidth * 0.27} 50

                    M ${root.width - root.wingWidth * 0.70} 2
                    Q ${root.width - root.wingWidth * 0.58} 20, ${root.width - root.wingWidth * 0.45} 55

                    M ${root.width - root.wingWidth * 0.70} 2
                    Q ${root.width - root.wingWidth * 0.68} 28, ${root.width - root.wingWidth * 0.65} 60
                `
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
