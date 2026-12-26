import QtQuick
import "BatSwarmLogic.js" as Logic

// Un murciélago: una Image del SVG en la pose del momento, sin capas ni efectos.
// Todas comparten el mismo sourceSize, así las 3 poses se rasterizan una sola vez y
// el resto sale de la caché de imágenes (cambiar de pose al aletear es inmediato).
Image {
    id: root

    property var bat: null
    property real time: 0
    property real swarmWidth: 0
    property real swarmHeight: 0
    property real aspect: 1
    property int durationMs: 2000
    property var sources: []

    readonly property var frame: root.bat
        ? Logic.batState(root.bat, root.time, root.aspect, root.durationMs)
        : ({ x: 0, y: 0, w: 0, h: 0, rotation: 0, pose: 0, visible: false })

    visible: root.frame.visible
    width: root.frame.w * root.swarmWidth
    height: root.frame.h * root.swarmHeight
    x: root.frame.x * root.swarmWidth - width / 2
    y: root.frame.y * root.swarmHeight - height / 2
    rotation: root.frame.rotation
    source: root.sources[root.frame.pose]
    // Lo bastante grande para los murciélagos más grandes (~30 % del alto) sin verse borrosos.
    sourceSize: Qt.size(512, 307)
    fillMode: Image.Stretch
    smooth: true
    mipmap: true
}
