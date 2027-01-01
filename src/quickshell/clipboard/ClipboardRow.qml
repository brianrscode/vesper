import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../core"

Item {
    id: root

    required property var entry
    property bool previewReady: false

    readonly property bool pinned: entry.pinned === true
    // Un fijado ya tiene su imagen en disco; el historial la decodifica a la caché.
    readonly property string previewPath: root.pinned ? entry.file
        : Quickshell.cacheDir + "/vesper-clipboard-" + entry.id + "." + entry.extension

    implicitHeight: 88

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    Process {
        id: previewProcess
        command: ["sh", "-c", "printf '%s\\n' " + root.shellQuote(root.entry.raw)
            + " | cliphist decode > " + root.shellQuote(root.previewPath)]
        running: root.entry.isImage && !root.pinned
        onExited: root.previewReady = true
    }

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: Theme.selection
        border.width: 1
        border.color: Qt.alpha(Theme.primary, 0.47)

        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 14

            Rectangle {
                Layout.preferredWidth: 116
                Layout.preferredHeight: 68
                Layout.alignment: Qt.AlignVCenter
                radius: 8
                color: Theme.border
                clip: true

                Image {
                    id: previewImage
                    anchors.fill: parent
                    source: (root.previewReady || root.pinned) ? "file://" + root.previewPath : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    text: I18n.t("clipboard.image")
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    visible: !previewImage.visible
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: I18n.t("clipboard.image")
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7

                    Image {
                        Layout.preferredWidth: 15
                        Layout.preferredHeight: 15
                        visible: root.pinned
                        source: "../assets/icons/clipboard/pin.svg"
                    }

                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 18
                        radius: 5
                        color: "#344160"

                        Text {
                            anchors.centerIn: parent
                            text: root.entry.extension.toUpperCase()
                            color: "#AFC4FF"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.entry.preview.replace(/^\[\[ binary data\s*/, "").replace(/\]\]$/, "")
                        color: Theme.subtext
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            // Clic derecho: fijar / quitar de fijados. Clic izquierdo: copiar.
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    ClipboardService.togglePin(root.entry)
                    return
                }
                ClipboardService.restore(root.entry)
                Mode.close()
            }
        }
    }
}
