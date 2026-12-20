import QtQuick
import "../core"

// Chevron that expands or collapses a notification body. Used by the floating
// popups and the notification list of the center panel.
Text {
    id: root

    property bool expanded: false
    signal toggled()

    text: String.fromCodePoint(expanded ? 0xF0143 : 0xF0140)
    color: mouse.containsMouse ? Theme.text : Theme.subtext
    font.family: "Symbols Nerd Font"
    font.pixelSize: 16

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -6
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
