pragma ComponentBehavior: Bound

import QtQuick
import "BatSwarmLogic.js" as Logic

// Enjambre de murciélagos negros que suben de abajo hacia arriba. Todo lo mueve un único
// valor `progress` (0..1); la semilla hace que el enjambre sea siempre el mismo.
Item {
    id: root

    property real progress: 0
    property int durationMs: 2000
    property int seed: 1337
    property int count: 80

    readonly property real aspect: height > 0 ? width / height : 16 / 9
    readonly property var bats: width > 0 && height > 0 ? Logic.generateBats(root.seed, root.count, root.aspect) : []
    readonly property var sources: [
        Qt.resolvedUrl("../assets/icons/lockscreen/bats/bat_spread.svg"),
        Qt.resolvedUrl("../assets/icons/lockscreen/bats/bat_raised.svg"),
        Qt.resolvedUrl("../assets/icons/lockscreen/bats/bat_wrapped.svg")
    ]

    Repeater {
        model: root.bats

        Bat {
            required property var modelData
            bat: modelData
            time: root.progress
            swarmWidth: root.width
            swarmHeight: root.height
            aspect: root.aspect
            durationMs: root.durationMs
            sources: root.sources
        }
    }
}
