import QtQuick
import "../core"

// TODO: Agregar panel
Row {
    spacing: 6
    visible: BatteryService.available

    Text {
        text: BatteryService.icon
        color: BatteryService.charging ? Theme.success
                                        // : (BatteryService.percentage <= 20 ? Theme.danger : Theme.subtext)
                                        : BatteryService.percentage <= 10 ? Theme.danger
                                        : BatteryService.percentage <= 20 ? Theme.warning
                                        : Theme.success
        font.family: Theme.fontMono
        font.pixelSize: 15
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        text: BatteryService.percentage + "%"
        color: Theme.subtext
        font.family: Theme.fontMono
        font.pixelSize: 11
        anchors.verticalCenter: parent.verticalCenter
    }
}
