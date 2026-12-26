import QtQuick

// Botón redondo con icono y etiqueta (suspender, reiniciar, apagar).
Item {
    id: root

    property real s: 1
    property string icon
    property string label
    signal clicked()

    width: Math.max(circle.width, caption.implicitWidth)
    height: circle.height + 8 * s + caption.implicitHeight

    Rectangle {
        id: circle
        anchors.horizontalCenter: parent.horizontalCenter
        width: 50 * root.s
        height: width
        radius: width / 2
        color: area.containsMouse || root.activeFocus ? "#45434f" : Theme.control
        border.color: root.activeFocus ? Theme.primary : "transparent"
        border.width: 1.5 * root.s

        Behavior on color { ColorAnimation { duration: 120 } }

        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: 20 * root.s
            color: Theme.text
        }
    }

    Text {
        id: caption
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: circle.bottom
        anchors.topMargin: 8 * root.s
        text: root.label
        color: Theme.subtext
        font.family: Theme.fontMono
        font.pixelSize: 11 * root.s
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()
}
