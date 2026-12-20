pragma ComponentBehavior: Bound

import QtQuick
import "../core"

// Menú del botón ⋯. Se coloca llenando la vista que lo contiene y se abre junto al botón:
//   moreMenu.open(boton, [{ text: "Olvidar", danger: true, action: () => ... }])
// Un clic fuera lo cierra.
Item {
    id: root

    property var entries: []
    property bool opened: false

    function open(anchor: Item, list: var): void {
        entries = list
        const point = anchor.mapToItem(root, 0, 0)
        card.x = Math.max(0, point.x + anchor.width - card.width)
        const below = point.y + anchor.height + 4
        card.y = below + card.height <= root.height ? below : Math.max(0, point.y - card.height - 4)
        opened = true
    }

    function close(): void {
        opened = false
    }

    anchors.fill: parent
    visible: opened
    z: 100

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    Rectangle {
        id: card
        width: 160
        height: column.implicitHeight + 12
        radius: 14
        color: Theme.surface
        border.width: 1
        border.color: Theme.border

        Column {
            id: column
            x: 6
            y: 6
            width: parent.width - 12

            Repeater {
                model: root.entries

                Rectangle {
                    id: entry
                    required property var modelData
                    width: column.width
                    height: 36
                    radius: 10
                    color: entryMouse.containsMouse ? Theme.surfaceHigh : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        text: entry.modelData.text
                        color: entry.modelData.danger ? Theme.danger : Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.bold: true
                    }

                    MouseArea {
                        id: entryMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.close()
                            entry.modelData.action()
                        }
                    }
                }
            }
        }
    }
}
