import QtQuick
import "../core"

Item {
    id: root

    required property var entries
    implicitHeight: textRows.implicitHeight

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: Theme.surfaceHigh
        border.width: 1
        border.color: Theme.border
    }

    Column {
        id: textRows
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top

        Repeater {
            model: root.entries

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                width: textRows.width
                height: Math.max(38, textLabel.implicitHeight + 20)

                Image {
                    anchors.left: parent.left
                    anchors.leftMargin: 13
                    anchors.top: parent.top
                    anchors.topMargin: 11
                    width: 15
                    height: 15
                    source: row.modelData.pinned ? "../assets/icons/clipboard/pin.svg"
                                                 : "../assets/icons/clipboard/text.svg"
                }

                Text {
                    id: textLabel
                    anchors.left: parent.left
                    anchors.leftMargin: 40
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.top: parent.top
                    anchors.topMargin: 10
                    text: row.modelData.preview
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Rectangle {
                    visible: row.index < root.entries.length - 1
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.bottom: parent.bottom
                    height: 1
                    color: Theme.border
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    // Clic derecho: fijar / quitar de fijados. Clic izquierdo: copiar.
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            ClipboardService.togglePin(row.modelData)
                            return
                        }
                        ClipboardService.restore(row.modelData)
                        Mode.close()
                    }
                }
            }
        }
    }
}
