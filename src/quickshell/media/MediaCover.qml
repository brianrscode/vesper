import QtQuick
import Quickshell.Widgets
import "../core"

// Circular cover art with a music-note fallback. With `rotates`, it spins like a
// vinyl while `spinning` is true and keeps its angle when paused.
ClippingRectangle {
    id: root

    property string source: ""
    property bool rotates: false
    property bool spinning: false

    radius: width / 2
    color: Theme.surfaceHigh

    Text {
        anchors.centerIn: parent
        visible: art.status !== Image.Ready
        text: String.fromCodePoint(0xF075A)
        color: Theme.subtext
        font.family: "Symbols Nerd Font"
        font.pixelSize: root.width * 0.45
    }

    Image {
        id: art
        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(root.width * 2, root.height * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }

    NumberAnimation on rotation {
        from: 0
        to: 360
        duration: 20000
        loops: Animation.Infinite
        running: root.rotates
        paused: root.rotates && !root.spinning
    }
}
