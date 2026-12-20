import QtQuick
import QtQuick.Layouts
import "../core"

// Encabezado de sección de lista: etiqueta en mayúsculas, contador y, opcionalmente,
// un indicador de actividad («Buscando…») a la derecha.
Item {
    id: root

    property string title
    property int count: 0
    property bool busy: false
    property string busyText

    implicitWidth: 360
    implicitHeight: 24

    RowLayout {
        anchors.fill: parent
        anchors.topMargin: 8
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        spacing: 8

        Text {
            text: root.title.toUpperCase()
            color: Theme.subtext
            font.family: Theme.fontMono
            font.pixelSize: 11
            font.bold: true
            font.letterSpacing: 0.88
        }

        Rectangle {
            Layout.preferredHeight: 18
            Layout.preferredWidth: Math.max(20, countText.implicitWidth + 12)
            radius: 9
            color: Theme.surfaceHigh

            Text {
                id: countText
                anchors.centerIn: parent
                text: root.count
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 10
            }
        }

        Item { Layout.fillWidth: true }

        Row {
            visible: root.busy
            spacing: 6

            Spinner { anchors.verticalCenter: parent.verticalCenter }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.busyText
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 11
            }
        }
    }
}
