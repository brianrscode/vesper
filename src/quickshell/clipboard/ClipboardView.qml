import QtQuick
import QtQuick.Layouts
import "../core"

Item {
    id: root

    property string query: ""
    property bool noticeVisible: false

    function matches(list) {
        const value = root.query.trim().toLowerCase()
        if (!value) return list
        return list.filter(item => item.preview.toLowerCase().includes(value)
            || (item.pinned && !item.isImage && item.text.toLowerCase().includes(value)))
    }

    // Fijados primero; el historial ya viene sin los elementos fijados.
    readonly property var pinnedItems: root.matches(ClipboardService.pinnedItems)
    readonly property var filteredItems: {
        ClipboardService.revision
        return root.matches(ClipboardService.history)
    }
    readonly property var pinnedImages: root.pinnedItems.filter(item => item.isImage)
    readonly property var pinnedTexts: root.pinnedItems.filter(item => !item.isImage)
    readonly property var imageItems: root.filteredItems.filter(item => item.isImage)
    readonly property var textItems: root.filteredItems.filter(item => !item.isImage)

    Connections {
        target: ClipboardService
        function onPinsFull(): void {
            root.noticeVisible = true
            noticeTimer.restart()
        }
    }

    Timer {
        id: noticeTimer
        interval: 2500
        onTriggered: root.noticeVisible = false
    }

    implicitWidth: 480
    implicitHeight: 438

    Component.onCompleted: ClipboardService.refresh()

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theme.base
        border.width: 1
        border.color: Theme.border
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                radius: 10
                color: Theme.surfaceHigh

                Image {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: "../assets/icons/clipboard/search.svg"
                }

                TextInput {
                    anchors.left: parent.left
                    anchors.leftMargin: 38
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    color: Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    clip: true
                    Accessible.role: Accessible.EditableText
                    Accessible.name: I18n.t("clipboard.search")
                    onTextChanged: root.query = text

                    Text {
                        anchors.fill: parent
                        text: I18n.t("clipboard.search")
                        color: Theme.subtext
                        font: parent.font
                        visible: !parent.text
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 86
                Layout.preferredHeight: 40
                radius: 10
                color: Theme.surfaceHigh

                Row {
                    anchors.centerIn: parent
                    spacing: 7

                    Image {
                        width: 15
                        height: 15
                        source: "../assets/icons/clipboard/clear.svg"
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.t("clipboard.clear")
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ClipboardService.clear()
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: "HISTORY"
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 1.2
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                Flickable {
                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: historyContent.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: historyContent
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: root.pinnedImages

                            delegate: ClipboardRow {
                                required property var modelData
                                entry: modelData
                                width: historyContent.width
                            }
                        }

                        ClipboardTextGroup {
                            width: historyContent.width
                            entries: root.pinnedTexts
                            visible: root.pinnedTexts.length > 0
                        }

                        // Separa los fijados del historial.
                        Rectangle {
                            width: historyContent.width
                            height: 1
                            color: Theme.border
                            visible: root.pinnedItems.length > 0 && root.filteredItems.length > 0
                        }

                        Repeater {
                            model: root.imageItems

                            delegate: ClipboardRow {
                                required property var modelData
                                entry: modelData
                                width: historyContent.width
                            }
                        }

                        ClipboardTextGroup {
                            width: historyContent.width
                            entries: root.textItems
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: I18n.t("clipboard.empty")
                    color: Theme.subtext
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    visible: root.filteredItems.length === 0 && root.pinnedItems.length === 0
                }

                // Aviso breve al intentar fijar con el máximo alcanzado.
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    width: noticeText.implicitWidth + 24
                    height: 30
                    radius: 10
                    color: Theme.surfaceHigh
                    border.width: 1
                    border.color: Theme.border
                    visible: root.noticeVisible

                    Text {
                        id: noticeText
                        anchors.centerIn: parent
                        text: I18n.t("clipboard.pinsFull").arg(ClipboardService.maxPins)
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
