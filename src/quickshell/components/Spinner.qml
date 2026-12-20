pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

// Indicador de actividad: el icono de refresh girando. `tint` lo recolorea (p. ej. sobre
// un botón azul); sin tint usa el color del SVG.
Item {
    id: root

    property bool running: true
    property color tint: "transparent"

    implicitWidth: 12
    implicitHeight: 12

    Image {
        id: icon
        anchors.fill: parent
        source: Qt.resolvedUrl("../assets/icons/shared/panel_refresh_small.svg")
        sourceSize.width: width
        sourceSize.height: height
        layer.enabled: root.tint.a > 0
        layer.effect: MultiEffect {
            colorization: 1
            colorizationColor: root.tint
        }

        RotationAnimator on rotation {
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
            running: root.running && root.visible
        }
    }
}
