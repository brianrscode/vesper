import QtQuick
import QtQuick.Shapes

// Mancha de color con degradado radial: opaca (según `strength`) en el centro y
// transparente en el borde del círculo inscrito. QtQuick no tiene un Rectangle con
// gradiente radial, por eso se dibuja con Shape.
//
// Uso:
//   GlowBlob { width: 1200; height: 1200; color: Theme.crimson; strength: 0.3 }
Shape {
    id: root

    property color color: "#ffffff"
    property real strength: 0.3

    // Mismo RGB con alfa distinto en ambos extremos para evitar bordes grisáceos.
    readonly property color centerColor: Qt.rgba(color.r, color.g, color.b, strength)
    readonly property color midColor: Qt.rgba(color.r, color.g, color.b, strength * 0.35)
    readonly property color edgeColor: Qt.rgba(color.r, color.g, color.b, 0)

    ShapePath {
        strokeColor: "transparent"
        startX: 0
        startY: 0

        fillGradient: RadialGradient {
            centerX: root.width / 2
            centerY: root.height / 2
            centerRadius: Math.min(root.width, root.height) / 2
            focalX: centerX
            focalY: centerY

            GradientStop { position: 0.0; color: root.centerColor }
            GradientStop { position: 0.5; color: root.midColor }
            GradientStop { position: 1.0; color: root.edgeColor }
        }

        PathLine { x: root.width; y: 0 }
        PathLine { x: root.width; y: root.height }
        PathLine { x: 0; y: root.height }
        PathLine { x: 0; y: 0 }
    }
}
