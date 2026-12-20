pragma ComponentBehavior: Bound

import QtQuick
import "../core"

// Señal en 4 barras (medidas del icono «señal N/4» de Figma, escaladas a `size`).
// `strength` va de 0 a 1; las barras apagadas usan `offColor`.
Item {
    id: root

    property real strength: 0
    property int size: 22
    property color onColor: Theme.text
    property color offColor: Theme.divider

    readonly property int level: strength >= 0.75 ? 4 : strength >= 0.5 ? 3 : strength >= 0.25 ? 2 : strength > 0 ? 1 : 0
    readonly property real unit: size / 22

    implicitWidth: size
    implicitHeight: size

    Repeater {
        model: [5.08, 8.46, 11.85, 15.23]

        Rectangle {
            required property real modelData
            required property int index
            x: (1.69 + index * 5.077) * root.unit
            y: (19.46 - modelData) * root.unit
            width: 2.96 * root.unit
            height: modelData * root.unit
            radius: root.unit
            color: index < root.level ? root.onColor : root.offColor
        }
    }
}
