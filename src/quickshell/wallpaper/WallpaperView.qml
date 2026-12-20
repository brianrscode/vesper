pragma ComponentBehavior: Bound

import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import "../core"

// Selector de wallpapers: búsqueda por nombre + carrusel con la imagen elegida al centro.
// Enter o clic en la central la aplica a todos los monitores.
Item {
    id: root
    implicitWidth: 1100
    implicitHeight: 330

    readonly property int itemWidth: 230
    readonly property int currentWidth: 330
    readonly property string query: searchInput.text.trim().toLowerCase()
    readonly property var filtered: query === ""
        ? WallpaperService.files
        : WallpaperService.files.filter(path => WallpaperService.nameOf(path).toLowerCase().includes(query))
    readonly property string selectedPath: carousel.currentIndex >= 0 && carousel.currentIndex < filtered.length
        ? filtered[carousel.currentIndex] : ""

    function focusSearch(): void {
        searchInput.forceActiveFocus()
    }

    function apply(path: string): void {
        if (path === "") return
        WallpaperService.setWallpaper("all", path)
        Mode.close()
    }

    function step(delta: int): void {
        if (carousel.count === 0) return
        carousel.currentIndex = Math.max(0, Math.min(carousel.count - 1, carousel.currentIndex + delta))
    }

    // Abre centrado en el fondo actual del monitor donde se mostró el panel.
    function selectCurrent(): void {
        const screen = Mode.targetScreen
        const current = WallpaperService.pathFor(screen ? screen.name : "")
        const index = filtered.indexOf(current)
        carousel.currentIndex = index >= 0 ? index : 0
        carousel.positionViewAtIndex(carousel.currentIndex, ListView.Center)
    }

    Timer {
        id: focusRetry
        interval: 120
        onTriggered: root.focusSearch()
    }

    Component.onCompleted: {
        WallpaperService.refresh()
        Qt.callLater(root.selectCurrent)
        Qt.callLater(root.focusSearch)
        focusRetry.start()
    }

    onQueryChanged: carousel.currentIndex = filtered.length > 0 ? 0 : -1

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theme.base
        border.color: Theme.border
        border.width: 2
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        anchors.topMargin: 12
        spacing: 10

        // Búsqueda
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            spacing: 12

            Image {
                source: Qt.resolvedUrl("../assets/icons/wallpaper/search.svg")
                Layout.alignment: Qt.AlignVCenter
            }

            TextInput {
                id: searchInput
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                color: Theme.text
                font.pixelSize: Theme.fontMd
                font.family: Theme.fontMono
                font.bold: true
                clip: true
                Accessible.role: Accessible.EditableText
                Accessible.name: I18n.t("wallpaper.search")

                Text {
                    anchors.fill: parent
                    text: I18n.t("wallpaper.search")
                    color: Theme.subtext
                    font: parent.font
                    visible: !parent.text
                    verticalAlignment: Text.AlignVCenter
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        Mode.close()
                    } else if (event.key === Qt.Key_Left) {
                        root.step(-1)
                    } else if (event.key === Qt.Key_Right) {
                        root.step(1)
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.apply(root.selectedPath)
                    } else {
                        return
                    }
                    event.accepted = true
                }
            }

            Text {
                text: WallpaperService.nameOf(WallpaperService.dir)
                color: Theme.subtext
                font.pixelSize: Theme.fontSm
                font.family: Theme.fontMono
                font.bold: true
                Layout.alignment: Qt.AlignVCenter
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        // Carrusel
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: carousel
                anchors.fill: parent
                orientation: ListView.Horizontal
                spacing: 14
                clip: true
                model: root.filtered
                cacheBuffer: 600
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: (width - root.currentWidth) / 2
                preferredHighlightEnd: (width + root.currentWidth) / 2
                highlightMoveDuration: 220
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                    id: card
                    required property string modelData
                    required property int index
                    readonly property bool isCurrent: ListView.isCurrentItem
                    readonly property string thumb: WallpaperService.thumbs[modelData] || ""

                    width: isCurrent ? root.currentWidth : root.itemWidth
                    height: carousel.height
                    opacity: isCurrent ? 1 : Math.max(0.35, 0.85 - Math.abs(index - carousel.currentIndex) * 0.12)

                    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    ClippingRectangle {
                        anchors.centerIn: parent
                        width: parent.width
                        height: card.isCurrent ? parent.height : parent.height * 0.7
                        radius: card.isCurrent ? 18 : 14
                        color: Theme.surfaceHigh
                        border.width: card.isCurrent ? 2 : 0
                        border.color: Theme.primary

                        Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                        Image {
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            // Sin miniatura y sin generación en curso (formato que vips no lee):
                            // se decodifica el original reducido.
                            source: card.thumb !== "" ? WallpaperService.fileUrl(card.thumb)
                                : WallpaperService.generating ? "" : WallpaperService.fileUrl(card.modelData)
                            sourceSize.width: 480
                            sourceSize.height: 270
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (card.isCurrent) root.apply(card.modelData)
                                else carousel.currentIndex = card.index
                            }
                        }
                    }
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                        if (delta !== 0) root.step(delta < 0 ? 1 : -1)
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: carousel.count === 0
                text: WallpaperService.files.length === 0 ? I18n.t("wallpaper.empty") : I18n.t("wallpaper.noMatches")
                color: Theme.subtext
                font.pixelSize: Theme.fontMd
                font.family: Theme.fontMono
            }
        }

        // Pie: nombre y posición
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 20

            Text {
                Layout.fillWidth: true
                text: WallpaperService.nameOf(root.selectedPath)
                color: Theme.text
                elide: Text.ElideMiddle
                font.pixelSize: Theme.fontSm
                font.family: Theme.fontMono
                font.bold: true
            }

            Text {
                visible: carousel.count > 0
                text: (carousel.currentIndex + 1) + "/" + carousel.count
                color: Theme.subtext
                font.pixelSize: Theme.fontSm
                font.family: Theme.fontMono
                font.bold: true
            }
        }
    }
}
