import QtQuick
import "../core"

// Botón en píldora (44 px de alto). `primary` lo pinta del color de acento; `busy`
// muestra un spinner y lo desactiva mientras dura la acción.
Rectangle {
    id: root

    property string text
    property bool primary: false
    property bool busy: false
    signal clicked()

    readonly property color baseColor: primary ? Theme.primary : Theme.border
    readonly property color textColor: primary ? Theme.base : Theme.text

    implicitWidth: content.implicitWidth + 32
    implicitHeight: 44
    radius: 22
    color: mouse.containsMouse && !busy ? Qt.lighter(baseColor, 1.15) : baseColor
    opacity: enabled ? (busy ? 0.75 : 1) : 0.4

    Behavior on color { ColorAnimation { duration: 100 } }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 8

        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.busy
            tint: root.textColor
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.textColor
            font.family: Theme.fontMono
            font.pixelSize: 12
            font.bold: true
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled && !root.busy
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
