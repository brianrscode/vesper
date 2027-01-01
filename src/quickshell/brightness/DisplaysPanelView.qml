pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../core"
import "../components"

// Panel "Pantallas" (modo "displays"): un slider por monitor. Se abre con un clic en la
// píldora de brillo o con `vesper ipc call brightness panel`. Los monitores sin control
// de brillo se listan atenuados con el motivo ("Sin DDC/CI").
Item {
    id: root

    implicitWidth: 420
    implicitHeight: layout.implicitHeight + 32

    // Al abrir, se relee el hardware por si el brillo cambió desde los botones del monitor.
    Component.onCompleted: BrightnessService.refresh()

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            text: I18n.t("brightness.displays")
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: 15
            font.bold: true
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            visible: BrightnessService.displays.length === 0
            text: I18n.t("brightness.noDisplays")
            color: Theme.subtext
            font.family: Theme.fontMono
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: BrightnessService.displays

            Rectangle {
                id: card
                required property var modelData

                readonly property real level: BrightnessService.levelOf(modelData.name)
                readonly property bool known: modelData.available && level >= 0
                readonly property bool focused: modelData.name === BrightnessService.targetName

                Layout.fillWidth: true
                implicitHeight: column.implicitHeight + 24
                radius: 18
                color: Theme.surfaceHigh
                border.color: focused ? Theme.primary : "transparent"
                border.width: focused ? 1 : 0
                opacity: modelData.available ? 1 : 0.6

                ColumnLayout {
                    id: column
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: BrightnessService.labelFor(card.modelData.name)
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            font.bold: true
                        }

                        Text {
                            text: card.modelData.name
                            color: Theme.subtext
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: card.modelData.available
                        spacing: 10

                        Text {
                            text: BrightnessService.iconFor(card.level, card.known)
                            color: Theme.primary
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 18
                        }

                        TrackSlider {
                            Layout.fillWidth: true
                            value: card.known ? card.level : 0
                            maxValue: BrightnessService.maxBrightness
                            dimmed: !card.known
                            onMoved: newValue => BrightnessService.setLevel(card.modelData.name, newValue, true)
                        }

                        Text {
                            Layout.preferredWidth: 44
                            horizontalAlignment: Text.AlignRight
                            text: card.known ? Math.round(card.level * 100) + "%" : "…"
                            color: Theme.text
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: !card.modelData.available
                        text: BrightnessService.unavailableReason(card.modelData.name)
                        color: Theme.subtext
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
