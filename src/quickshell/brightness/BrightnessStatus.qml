import QtQuick
import "../core"

Row {
    spacing: 6
    visible: BrightnessService.ready

    Text {
        text: BrightnessService.icon
        color: Theme.primary
        font.family: Theme.fontMono
        font.pixelSize: 15
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        text: BrightnessService.percent + "%"
        color: Theme.subtext
        font.family: Theme.fontMono
        font.pixelSize: 11
        anchors.verticalCenter: parent.verticalCenter
    }
}
