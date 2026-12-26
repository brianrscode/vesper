import QtQuick

// Cápsula de la barra superior (sesión, batería). El contenido va en `row`.
Rectangle {
    id: root

    property real s: 1
    property bool clickable: false
    default property alias content: row.data
    signal clicked()

    implicitWidth: row.implicitWidth + 36 * s
    implicitHeight: 43 * s
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: area.containsMouse && clickable ? Theme.surfaceHigh : Theme.surface
    border.color: Theme.border
    border.width: Math.max(1, 1.5 * s)

    Behavior on color { ColorAnimation { duration: 120 } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 9 * root.s
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.clickable
        hoverEnabled: true
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
