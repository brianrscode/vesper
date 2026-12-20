import QtQuick

// Previous / play-pause / next row, shared by the capsule and the full player.
Row {
    id: root

    property int iconSize: 18
    property color color

    spacing: 10

    MediaButton {
        anchors.verticalCenter: parent.verticalCenter
        text: String.fromCodePoint(0xF04AE)
        color: root.color
        font.pixelSize: root.iconSize
        enabled: MediaService.canPrevious
        onClicked: MediaService.previous()
    }

    MediaButton {
        anchors.verticalCenter: parent.verticalCenter
        text: String.fromCodePoint(MediaService.playing ? 0xF03E4 : 0xF040A)
        color: root.color
        font.pixelSize: root.iconSize
        enabled: MediaService.canToggle
        onClicked: MediaService.togglePlaying()
    }

    MediaButton {
        anchors.verticalCenter: parent.verticalCenter
        text: String.fromCodePoint(0xF04AD)
        color: root.color
        font.pixelSize: root.iconSize
        enabled: MediaService.canNext
        onClicked: MediaService.next()
    }
}
