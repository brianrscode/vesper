import QtQuick
import QtQuick.Layouts
import "../core"

// Full player: source app, spinning cover, title/artist, seekable progress and
// previous / play-pause / next.
Item {
    id: root

    implicitWidth: 300
    implicitHeight: page.implicitHeight

    function formatTime(seconds: real): string {
        const total = Math.max(0, Math.floor(seconds));
        const s = total % 60;
        return Math.floor(total / 60) + ":" + (s < 10 ? "0" : "") + s;
    }

    ColumnLayout {
        id: page
        width: parent.width
        spacing: 12

        // Source app; with several players a click switches to the next one.
        Text {
            id: source
            Layout.fillWidth: true
            text: !MediaService.available ? I18n.t("media.nothing")
                : MediaService.identity + (MediaService.hasMultiple ? "  " + String.fromCodePoint(0xF04E1) : "")
            color: sourceMouse.containsMouse && MediaService.hasMultiple ? Theme.text : Theme.subtext
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSm
            elide: Text.ElideRight

            MouseArea {
                id: sourceMouse
                anchors.fill: parent
                enabled: MediaService.hasMultiple
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: MediaService.cyclePlayer()
            }
        }

        MediaCover {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 170
            Layout.preferredHeight: 170
            source: MediaService.artUrl
            rotates: true
            spinning: MediaService.playing
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: MediaService.title || I18n.t("media.unknownTitle")
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontLg
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: MediaService.artist
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSm
                elide: Text.ElideRight
            }
        }

        // Progress bar. While dragging it previews the target and seeks on release.
        Item {
            id: progress
            Layout.fillWidth: true
            Layout.preferredHeight: 14
            enabled: MediaService.canSeek

            property bool dragging: false
            property real dragRatio: 0
            readonly property real ratio: dragging ? dragRatio
                : (MediaService.length > 0 ? Math.min(1, MediaService.position / MediaService.length) : 0)

            function ratioAt(x: real): real {
                return Math.max(0, Math.min(1, x / width));
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 4
                radius: 2
                color: Theme.surfaceHigh

                Rectangle {
                    width: parent.width * progress.ratio
                    height: parent.height
                    radius: parent.radius
                    color: Theme.primary
                }
            }

            Rectangle {
                visible: progress.enabled
                anchors.verticalCenter: parent.verticalCenter
                x: progress.width * progress.ratio - width / 2
                width: 12
                height: 12
                radius: 6
                color: Theme.primary
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => {
                    progress.dragRatio = progress.ratioAt(mouse.x);
                    progress.dragging = true;
                }
                onPositionChanged: mouse => progress.dragRatio = progress.ratioAt(mouse.x)
                onReleased: {
                    MediaService.seek(progress.dragRatio * MediaService.length);
                    progress.dragging = false;
                }
                onCanceled: progress.dragging = false
            }
        }

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: root.formatTime(progress.ratio * MediaService.length)
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontXs
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.formatTime(MediaService.length)
                color: Theme.subtext
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontXs
            }
        }

        MediaControls {
            Layout.alignment: Qt.AlignHCenter
            color: Theme.text
            iconSize: 26
            spacing: 28
        }
    }
}
