import QtQuick
import "../core"

// Bar capsule: circular cover plus previous / play-pause / next.
// Clicking the cover opens the full player. Hidden when there is no player.
Rectangle {
    id: root

    property var screen: null

    visible: MediaService.available
    implicitWidth: content.implicitWidth + 15
    implicitHeight: 31
    radius: height / 2
    color: Theme.primary

    Row {
        id: content
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        MediaCover {
            width: root.height - 2
            height: width
            source: MediaService.artUrl

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Mode.show("media", root.screen)
            }
        }

        MediaControls {
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text
            iconSize: 20
        }
    }
}
