pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import "../core"
import "../components"

// Panel de audio (diseño "panel de audio" de Figma): salida, entrada y volumen por aplicación.
// Todo el estado vive en AudioService; aquí solo se muestra y se reenvían las acciones.
Item {
    id: root

    // El volumen por aplicación empieza plegado cada vez que se abre el panel.
    property bool appsExpanded: false

    implicitWidth: 420
    implicitHeight: layout.implicitHeight + 32

    // Nivel del micrófono: solo se mide mientras el panel existe.
    PwNodePeakMonitor {
        id: inputPeak
        node: AudioService.source
        enabled: AudioService.inputReady
    }

    component SectionCard: Rectangle {
        default property alias content: column.data
        property alias spacing: column.spacing

        Layout.fillWidth: true
        implicitHeight: column.implicitHeight + 24
        radius: 18
        color: Theme.surfaceHigh

        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8
        }
    }

    component SectionLabel: Text {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        Layout.preferredHeight: 16
        color: Theme.subtext
        font.family: Theme.fontMono
        font.pixelSize: 11
        font.bold: true
        font.letterSpacing: 0.88
    }

    // Botón de silencio + slider + porcentaje.
    component ChannelRow: RowLayout {
        id: channel
        property string icon: ""
        property string muteLabel: ""
        property real value: 0
        property bool muted: false
        signal muteClicked()
        signal moved(real newValue)

        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            radius: 14
            color: channel.muted ? Theme.danger : Theme.border
            Accessible.role: Accessible.Button
            Accessible.name: channel.muteLabel

            Image {
                anchors.centerIn: parent
                source: Qt.resolvedUrl("../assets/icons/audio/" + channel.icon)
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: channel.muteClicked()
            }
        }

        TrackSlider {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            value: channel.value
            maxValue: AudioService.maxVolume
            dimmed: channel.muted
            onMoved: newValue => channel.moved(newValue)
        }

        Text {
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignRight
            text: Math.round(channel.value * 100) + " %"
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: 13
            font.bold: true
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theme.surface
        border.color: Theme.border
        border.width: 2
    }

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        // ── Cabecera ──
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            Layout.leftMargin: 4
            Layout.rightMargin: 4

            Text {
                Layout.fillWidth: true
                text: I18n.t("audio.title")
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 15
                font.bold: true
            }

            Rectangle {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                radius: 14
                color: mixerArea.containsMouse ? Theme.border : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: I18n.t("audio.openMixer")

                Image {
                    anchors.centerIn: parent
                        source: Qt.resolvedUrl("../assets/icons/audio/audio_mixer.svg")
                }

                MouseArea {
                    id: mixerArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        AudioService.openMixer()
                        Mode.close()
                    }
                }
            }
        }

        // ── Salida ──
        SectionCard {
            SectionLabel { text: I18n.t("audio.output").toUpperCase() }

            ChannelRow {
                icon: "audio_volume.svg"
                muteLabel: I18n.t("audio.muteOutput")
                value: AudioService.volumeNormalized
                muted: AudioService.muted
                onMuteClicked: AudioService.setMuted(!AudioService.muted)
                onMoved: newValue => {
                    AudioService.setMuted(false)
                    AudioService.setVolume(newValue)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: AudioService.outputs

                    AudioDeviceRow {
                        required property var modelData
                        readonly property var info: AudioService.deviceInfo(modelData)
                        title: info.title
                        subtitle: info.subtitle
                        kind: info.kind
                        active: modelData === AudioService.sink
                        onClicked: AudioService.setDefaultOutput(modelData)
                    }
                }
            }
        }

        // ── Entrada ──
        SectionCard {
            SectionLabel { text: I18n.t("audio.input").toUpperCase() }

            ChannelRow {
                icon: "audio_mic.svg"
                muteLabel: I18n.t("audio.muteInput")
                value: AudioService.inputVolume
                muted: AudioService.inputMuted
                onMuteClicked: AudioService.setInputMuted(!AudioService.inputMuted)
                onMoved: newValue => {
                    AudioService.setInputMuted(false)
                    AudioService.setInputVolume(newValue)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 54
                Layout.rightMargin: 4
                Layout.bottomMargin: 4
                spacing: 10

                Text {
                    Layout.preferredWidth: 34
                    text: I18n.t("audio.level")
                    color: Theme.subtext
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    radius: 2
                    color: Theme.border
                    clip: true

                    Rectangle {
                        height: parent.height
                        radius: 2
                        color: Theme.success
                        width: parent.width * (AudioService.inputMuted ? 0 : Math.min(1, inputPeak.peak))

                        Behavior on width {
                            NumberAnimation { duration: 80 }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: AudioService.inputs

                    AudioDeviceRow {
                        required property var modelData
                        readonly property var info: AudioService.deviceInfo(modelData)
                        title: info.title
                        subtitle: info.subtitle
                        kind: info.kind
                        active: modelData === AudioService.source
                        onClicked: AudioService.setDefaultInput(modelData)
                    }
                }
            }
        }

        // ── Volumen por aplicación ──
        SectionCard {
            spacing: 4

            // Todo el encabezado es el botón para desplegar.
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 44

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 4
                    anchors.rightMargin: 4
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("audio.perApp")
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Rectangle {
                        Layout.preferredHeight: 22
                        Layout.preferredWidth: Math.max(22, countText.implicitWidth + 14)
                        radius: 11
                        color: Theme.primary

                        Text {
                            id: countText
                            anchors.centerIn: parent
                            text: AudioService.streams.length
                            color: Theme.base
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    Image {
                        source: Qt.resolvedUrl("../assets/icons/audio/audio_chevron.svg")
                        rotation: root.appsExpanded ? 180 : 0

                        Behavior on rotation {
                            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                        }
                    }

                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.appsExpanded = !root.appsExpanded
                }
            }

            Text {
                visible: root.appsExpanded && AudioService.streams.length === 0
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.bottomMargin: 4
                text: I18n.t("audio.noApps")
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: 11
            }

            Repeater {
                model: root.appsExpanded ? AudioService.streams : []

                RowLayout {
                    id: appRow
                    required property var modelData
                    readonly property real volume: modelData.ready ? modelData.audio.volume : 0
                    readonly property bool muted: modelData.ready && modelData.audio.muted

                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    spacing: 10

                    Text {
                        Layout.preferredWidth: 96
                        text: AudioService.streamName(appRow.modelData)
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    TrackSlider {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        value: appRow.volume
                        maxValue: AudioService.maxVolume
                        dimmed: appRow.muted
                        onMoved: newValue => AudioService.setStreamVolume(appRow.modelData, newValue)
                    }

                    Text {
                        Layout.preferredWidth: 44
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(appRow.volume * 100) + " %"
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.bold: true
                    }
                }
            }
        }
    }
}
