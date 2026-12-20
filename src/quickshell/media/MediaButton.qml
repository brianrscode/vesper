import QtQuick
import "../core"

// Glyph button used by the media capsule and the full player.
Text {
    id: root

    property alias hovered: mouse.containsMouse
    signal clicked()

    color: Theme.text
    font.family: "Symbols Nerd Font"
    font.pixelSize: 18
    opacity: !enabled ? 0.4 : (mouse.containsMouse ? 1 : 0.85)

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
