pragma ComponentBehavior: Bound

import QtQuick
import "../core"

// Tarjeta de un estilo ("face") para la página Themes: miniatura en vivo + nombre traducido.
// Solo recibe la entrada del registro (WorkspaceFaces/ClockFaces); nunca conoce rutas de archivos.
Rectangle {
    id: card

    property var entry: null
    property bool selected: false
    // Objeto `widget` para la face (null en las faces que no lo usan, como el reloj).
    property var faceWidget: null
    signal picked()

    width: 172
    height: 96
    radius: 14
    color: Theme.base
    border.color: selected ? Theme.primary : Theme.divider
    border.width: selected ? 2 : 1

    Item {
        id: previewArea
        anchors.top: parent.top
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.rightMargin: 8
        height: 56
        clip: true

        // La face se carga a su tamaño natural y se escala para caber (sin agrandarla).
        // enabled: false -> la miniatura no recibe clics ni hover; la tarjeta es la que responde.
        Loader {
            id: preview
            anchors.centerIn: parent
            enabled: false
            source: card.entry ? card.entry.source : ""
            scale: implicitWidth > 0 && implicitHeight > 0
                ? Math.min(1, previewArea.width / implicitWidth, previewArea.height / implicitHeight)
                : 1
        }

        Binding {
            target: preview.item
            property: "widget"
            value: card.faceWidget
            when: card.faceWidget !== null && preview.status === Loader.Ready
        }
    }

    Text {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        horizontalAlignment: Text.AlignHCenter
        text: card.entry ? I18n.t(card.entry.label) : ""
        color: card.selected ? Theme.primary : Theme.text
        font.family: Theme.fontMono
        font.pixelSize: 12
        font.weight: Font.Medium
        elide: Text.ElideRight
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: card.picked()
    }
}
