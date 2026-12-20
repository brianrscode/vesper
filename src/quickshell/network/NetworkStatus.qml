import QtQuick
import "../core"

// Widget de la barra: el icono de red y, al hacer clic, abre el panel de red.
Item {
    id: root

    property var screen: null
    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    NetworkIcon {
        id: icon
        anchors.verticalCenter: parent.verticalCenter
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Mode.show("network", root.screen)
    }
}
