import QtQuick
import QtQuick.Layouts
import "../core"

// Fila de un dispositivo de audio: icono, nombre, detalle y marca si es el activo.
Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    // "speaker", "headphones", "monitor" o "mic": nombre del icono en assets/icons.
    property string kind: "speaker"
    property bool active: false

    signal clicked()

    Layout.fillWidth: true
    implicitHeight: 51
    radius: 14
    color: active ? Theme.selection : (area.containsMouse ? Theme.border : "transparent")
    border.width: 1
    border.color: active ? Qt.alpha(Theme.primary, 0.4) : "transparent"

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 12

        Rectangle {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            radius: 10
            color: root.active ? Theme.primary : Theme.border

            Image {
                anchors.centerIn: parent
                    source: Qt.resolvedUrl("../assets/icons/audio/audio_device_" + root.kind
                    + (root.active ? "_active" : "") + ".svg")
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                Layout.fillWidth: true
                text: root.title
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.subtitle
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        Image {
            visible: root.active
                    source: Qt.resolvedUrl("../assets/icons/audio/audio_check.svg")
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.active ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: if (!root.active) root.clicked()
    }
}
