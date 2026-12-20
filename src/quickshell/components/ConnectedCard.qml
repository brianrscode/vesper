import QtQuick
import QtQuick.Layouts
import "../core"

// Tarjeta de lo que está conectado (red o dispositivo): chip azul, nombre completo,
// «Conectado · detalles», un hueco a la derecha (señal, batería) y debajo
// Desconectar a todo el ancho más el botón ⋯.
Rectangle {
    id: root

    property string icon
    property string glyph
    property string title
    property string statusText
    property string details
    property string disconnectText
    default property alias trailing: trailingRow.data
    signal disconnectClicked()
    signal moreClicked(Item anchor)

    implicitWidth: 368
    implicitHeight: column.implicitHeight + 20
    radius: 14
    color: Theme.surfaceHigh
    border.width: 1
    border.color: Qt.alpha(Theme.primary, 0.33)

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: 10
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                radius: 12
                color: Theme.primary

                Image {
                    anchors.centerIn: parent
                    visible: root.icon !== ""
                    source: root.icon !== "" ? Qt.resolvedUrl("../assets/icons/" + root.icon) : ""
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.icon === ""
                    text: root.glyph
                    color: Theme.base
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 18
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: root.title
                    color: Theme.text
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    font.bold: true
                }

                Text {
                    Layout.fillWidth: true
                    textFormat: Text.StyledText
                    text: "<b><font color=\"" + Theme.success + "\">" + root.statusText + "</font></b>"
                        + (root.details !== "" ? " · " + root.details : "")
                    color: Theme.subtext
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                }
            }

            Row {
                id: trailingRow
                Layout.alignment: Qt.AlignVCenter
                spacing: 8
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            PillAction {
                Layout.fillWidth: true
                text: root.disconnectText
                onClicked: root.disconnectClicked()
            }

            IconButton {
                id: moreButton
                icon: "shared/panel_more.svg"
                onClicked: root.moreClicked(moreButton)
            }
        }
    }
}
