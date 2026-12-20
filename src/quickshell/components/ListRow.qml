import QtQuick
import QtQuick.Layouts
import "../core"

// Fila de lista de los paneles (redes, dispositivos): chip con icono, título, subtítulo
// y una ranura de acciones a la derecha. Se resalta al pasar el cursor; `hovered` sirve
// para mostrar acciones solo en hover.
Rectangle {
    id: root

    // Icono SVG de assets/icons, o `glyph` (Nerd Font) si no hay SVG para ese caso.
    property string icon
    property string glyph
    property string title
    property string subtitle
    property color subtitleColor: Theme.subtext
    property bool clickable: false
    readonly property bool hovered: hover.hovered
    default property alias actions: actionsRow.data
    signal clicked()

    implicitWidth: 368
    implicitHeight: Math.max(60, content.implicitHeight + 16)
    radius: 14
    color: hovered ? Theme.surfaceHigh : "transparent"

    Behavior on color { ColorAnimation { duration: 100 } }

    HoverHandler { id: hover }

    MouseArea {
        anchors.fill: parent
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    RowLayout {
        id: content
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 12

        Rectangle {
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            radius: 12
            color: Theme.border

            Image {
                anchors.centerIn: parent
                visible: root.icon !== ""
                source: root.icon !== "" ? Qt.resolvedUrl("../assets/icons/" + root.icon) : ""
            }

            Text {
                anchors.centerIn: parent
                visible: root.icon === ""
                text: root.glyph
                color: Theme.subtext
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
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            Text {
                Layout.fillWidth: true
                visible: root.subtitle !== ""
                text: root.subtitle
                color: root.subtitleColor
                elide: Text.ElideRight
                font.family: Theme.fontMono
                font.pixelSize: 11
            }
        }

        Row {
            id: actionsRow
            Layout.alignment: Qt.AlignVCenter
            spacing: 8
        }
    }
}
