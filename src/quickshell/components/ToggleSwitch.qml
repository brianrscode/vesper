import QtQuick
import "../core"

// Interruptor de 44×24. No cambia su propio estado: emite `toggled` y quien lo usa
// actualiza `checked` desde su servicio, así nunca se desincroniza.
Rectangle {
    id: root

    property bool checked: false
    signal toggled()

    implicitWidth: 44
    implicitHeight: 24
    radius: height / 2
    color: checked ? Theme.primary : Theme.border
    opacity: enabled ? 1 : 0.4

    Behavior on color { ColorAnimation { duration: 120 } }

    Rectangle {
        width: 18
        height: 18
        radius: width / 2
        y: 3
        x: root.checked ? root.width - width - 3 : 3
        color: root.checked ? Theme.base : Theme.subtext

        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
