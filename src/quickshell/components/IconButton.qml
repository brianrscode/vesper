import QtQuick
import "../core"

// Botón cuadrado de 44 px con un icono SVG de assets/icons. `round` lo hace circular
// (botón Volver) y `baseColor` le da fondo fijo.
Rectangle {
    id: root

    property string icon
    property bool round: false
    property color baseColor: "transparent"
    property color hoverColor: Theme.surfaceHigh
    signal clicked()

    implicitWidth: 44
    implicitHeight: 44
    radius: round ? width / 2 : 14
    color: mouse.containsMouse && enabled ? hoverColor : baseColor
    opacity: enabled ? 1 : 0.4

    Behavior on color { ColorAnimation { duration: 100 } }

    Image {
        anchors.centerIn: parent
        source: Qt.resolvedUrl("../assets/icons/" + root.icon)
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
