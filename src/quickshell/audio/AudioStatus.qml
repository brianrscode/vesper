import QtQuick
import QtQuick.Layouts
import "../core"

// Widget de la barra: icono y volumen. Clic abre el panel de audio; clic derecho silencia.
Item {
    id: root

    property var screen: null
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight

    RowLayout {
        id: content
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Text {
            text: AudioService.icon
            color: AudioService.muted ? Theme.muted : Theme.primary
            font.family: Theme.fontMono
            font.pixelSize: 15
            Layout.alignment: Qt.AlignVCenter
        }

        Text {
            text: AudioService.ready && !AudioService.muted ? AudioService.vol + "%" : "-"
            color: Theme.muted
            font.family: Theme.fontMono
            font.pixelSize: 11
            Layout.alignment: Qt.AlignVCenter
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) AudioService.setMuted(!AudioService.muted)
            else Mode.toggle("audio")
        }
    }
}
