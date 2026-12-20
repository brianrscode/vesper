pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import "../components"
import "../core"

// Panel de Bluetooth: dispositivos conectados en tarjeta propia (con batería), emparejados
// y disponibles. Busca dispositivos mientras está abierto.
// Dibuja su propio fondo (modo "bare" en shell/ModeRegistry.qml).
Item {
    id: root

    readonly property int maxListHeight: 520

    implicitWidth: 400
    implicitHeight: page.implicitHeight + 32

    Component.onCompleted: BluetoothService.setDiscovering(true)
    Component.onDestruction: BluetoothService.setDiscovering(false)

    Connections {
        target: BluetoothService
        function onEnabledChanged(): void {
            if (BluetoothService.enabled) BluetoothService.setDiscovering(true)
        }
    }

    function forgetEntry(device): var {
        return { text: I18n.t("bluetooth.forget"), danger: true, action: () => BluetoothService.forget(device) }
    }

    function batteryColor(level: real): color {
        if (level < 0.15) return Theme.danger
        if (level < 0.3) return Theme.warning
        return Theme.success
    }

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theme.base
        border.color: Theme.border
        border.width: 2
    }

    ColumnLayout {
        id: page
        x: 16
        y: 16
        width: parent.width - 32
        spacing: 8

        // Encabezado: título, buscar de nuevo e interruptor.
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            spacing: 0

            Text {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                text: I18n.t("bluetooth.title")
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: 16
                font.bold: true
            }

            IconButton {
                visible: BluetoothService.enabled
                        icon: "shared/panel_refresh.svg"
                onClicked: BluetoothService.toggleDiscovery()
            }

            Item {
                Layout.preferredWidth: 56
                Layout.preferredHeight: 44

                ToggleSwitch {
                    anchors.centerIn: parent
                    enabled: !!BluetoothService.adapter
                    checked: BluetoothService.enabled
                    onToggled: BluetoothService.toggle()
                }
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.topMargin: 12
            Layout.bottomMargin: 12
            visible: !BluetoothService.enabled || BluetoothService.devices.length === 0
            horizontalAlignment: Text.AlignHCenter
            color: Theme.subtext
            font.family: Theme.fontMono
            font.pixelSize: 13
            text: {
                if (!BluetoothService.adapter) return I18n.t("bluetooth.noAdapter")
                if (!BluetoothService.enabled) return I18n.t("bluetooth.disabled")
                return BluetoothService.discovering ? I18n.t("bluetooth.scanning") : I18n.t("bluetooth.noDevices")
            }
        }

        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(sections.implicitHeight, root.maxListHeight)
            visible: BluetoothService.enabled && BluetoothService.devices.length > 0
            contentHeight: sections.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ColumnLayout {
                id: sections
                width: parent.width
                spacing: 8

                Repeater {
                    model: BluetoothService.connectedDevices

                    ConnectedCard {
                        id: card
                        required property var modelData

                        Layout.fillWidth: true
                        icon: BluetoothService.typeIcon(modelData, true)
                        glyph: BluetoothService.typeGlyph(modelData)
                        title: modelData.name || modelData.deviceName || modelData.address
                        statusText: I18n.t("bluetooth.connected")
                        details: BluetoothService.typeLabel(modelData)
                        disconnectText: I18n.t("bluetooth.disconnect")
                        onDisconnectClicked: BluetoothService.disconnect(modelData)
                        onMoreClicked: anchor => moreMenu.open(anchor, [root.forgetEntry(card.modelData)])

                        // Batería del dispositivo, si la reporta.
                        Rectangle {
                            visible: card.modelData.batteryAvailable
                            width: battery.implicitWidth + 16
                            height: 24
                            radius: 10
                            color: Theme.border

                            Row {
                                id: battery
                                anchors.centerIn: parent
                                spacing: 6

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 16
                                    height: 8
                                    radius: 2
                                    color: root.batteryColor(card.modelData.battery)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Math.round(card.modelData.battery * 100) + " %"
                                    color: Theme.text
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                        }
                    }
                }

                SectionHeader {
                    Layout.fillWidth: true
                    visible: BluetoothService.pairedDevices.length > 0
                    title: I18n.t("bluetooth.paired")
                    count: BluetoothService.pairedDevices.length
                }

                Repeater {
                    model: BluetoothService.pairedDevices

                    ListRow {
                        id: pairedRow
                        required property var modelData
                        readonly property bool connecting: modelData.state === BluetoothDeviceState.Connecting

                        Layout.fillWidth: true
                        icon: BluetoothService.typeIcon(modelData, false)
                        glyph: BluetoothService.typeGlyph(modelData)
                        title: modelData.name || modelData.deviceName || modelData.address
                        subtitle: BluetoothService.typeLabel(modelData)

                        PillAction {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: pairedRow.hovered || pairedRow.connecting
                            busy: pairedRow.connecting
                            text: I18n.t("bluetooth.connect")
                            onClicked: BluetoothService.connect(pairedRow.modelData)
                        }

                        IconButton {
                            id: pairedMore
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "shared/panel_more.svg"
                            onClicked: moreMenu.open(pairedMore, [root.forgetEntry(pairedRow.modelData)])
                        }
                    }
                }

                SectionHeader {
                    Layout.fillWidth: true
                    visible: BluetoothService.availableDevices.length > 0 || BluetoothService.discovering
                    title: I18n.t("bluetooth.available")
                    count: BluetoothService.availableDevices.length
                    busy: BluetoothService.discovering
                    busyText: I18n.t("bluetooth.scanning")
                }

                Repeater {
                    model: BluetoothService.availableDevices

                    ListRow {
                        id: availableRow
                        required property var modelData

                        Layout.fillWidth: true
                        icon: BluetoothService.typeIcon(modelData, false)
                        glyph: BluetoothService.typeGlyph(modelData)
                        title: modelData.name || modelData.deviceName || modelData.address
                        subtitle: BluetoothService.typeLabel(modelData)

                        PillAction {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !availableRow.modelData.pairing
                            primary: true
                            text: I18n.t("bluetooth.pair")
                            onClicked: BluetoothService.connect(availableRow.modelData)
                        }

                        // Mientras empareja: spinner y texto. Un clic cancela.
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: availableRow.modelData.pairing
                            spacing: 6

                            Spinner { anchors.verticalCenter: parent.verticalCenter }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.t("bluetooth.pairing")
                                color: Theme.subtext
                                font.family: Theme.fontMono
                                font.pixelSize: 11

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothService.cancelPair(availableRow.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    MoreMenu { id: moreMenu }
}
