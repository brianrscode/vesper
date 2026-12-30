import QtQuick
import QtQuick.Shapes
import "../core"

// Silueta de murciélago de la barra: cuerpo central con alas festoneadas a los lados
// y los "huesos" de los dedos dibujados encima. Escala con el tamaño:
//   - width:     ancho total (alas incluidas).
//   - height:    alto de la figura; el diseño original mide 70 px y todas las
//                coordenadas verticales se escalan en proporción a ese alto.
//   - wingWidth: ancho de cada ala; las coordenadas horizontales de las alas
//                se escalan en proporción a ella (diseño original: 110 px).
// Con 70 px de alto y alas de 110 px el dibujo es exactamente el de la barra.
Shape {
    id: root

    property real wingWidth: designWingWidth

    // Medidas del diseño original de la barra; no se tocan.
    readonly property real designHeight: 70
    readonly property real designWingWidth: 110

    // Escalas respecto al diseño original.
    readonly property real sy: height / designHeight
    readonly property real sx: wingWidth / designWingWidth

    // Bordes superior e inferior del cuerpo central (donde va el contenido).
    readonly property real barTop: 10 * sy
    readonly property real barBottom: 50 * sy

    // Apariencia. Por defecto, la de la barra.
    property color fillColor: Theme.base
    property color borderColor: Theme.border
    property real borderWidth: 2
    property color boneColor: "#1d1d29"
    property real boneWidth: 1.5

    // Coordenadas auxiliares: `vy(v)` escala un valor vertical del diseño y
    // `tip` es la punta exterior del ala.
    function vy(v) { return v * sy }
    readonly property real tip: 15 * sx

    readonly property string outlinePath: `
        M ${wingWidth} ${barTop}

        C ${wingWidth * 0.8} ${barTop + vy(1)},
          ${wingWidth * 0.85} ${vy(10)},
          ${wingWidth * 0.70} ${vy(1)}

        C ${wingWidth * 0.40} ${vy(1)},
          ${wingWidth * 0.10} ${vy(15)},
          ${tip} ${vy(40)}

        Q ${wingWidth * 0.28} ${vy(30)}, ${wingWidth * 0.28} ${vy(50)}

        Q ${wingWidth * 0.40} ${vy(30)}, ${wingWidth * 0.46} ${vy(55)}

        Q ${wingWidth * 0.60} ${vy(30)}, ${wingWidth * 0.65} ${vy(60)}

        Q ${wingWidth * 0.77} ${vy(30)}, ${wingWidth} ${barBottom}

        L ${width - wingWidth} ${barBottom}

        Q ${width - wingWidth * 0.77} ${vy(30)}, ${width - wingWidth * 0.65} ${vy(60)}

        Q ${width - wingWidth * 0.60} ${vy(30)}, ${width - wingWidth * 0.46} ${vy(55)}

        Q ${width - wingWidth * 0.40} ${vy(30)}, ${width - wingWidth * 0.28} ${vy(50)}

        Q ${width - wingWidth * 0.28} ${vy(30)}, ${width - tip} ${vy(40)}

        C ${width - wingWidth * 0.10} ${vy(15)},
          ${width - wingWidth * 0.40} ${vy(1)},
          ${width - wingWidth * 0.70} ${vy(2)}

        C ${width - wingWidth * 0.85} ${vy(10)},
          ${width - wingWidth * 0.8} ${barTop + vy(1)},
          ${width - wingWidth} ${barTop}

        Z
    `

    readonly property string bonesPath: `
        M ${wingWidth * 0.70} ${vy(2)}
        Q ${wingWidth * 0.38} ${vy(15)}, ${tip} ${vy(39)}

        M ${wingWidth * 0.70} ${vy(2)}
        Q ${wingWidth * 0.40} ${vy(22)}, ${wingWidth * 0.27} ${vy(50)}

        M ${wingWidth * 0.70} ${vy(2)}
        Q ${wingWidth * 0.58} ${vy(20)}, ${wingWidth * 0.45} ${vy(55)}

        M ${wingWidth * 0.70} ${vy(2)}
        Q ${wingWidth * 0.68} ${vy(28)}, ${wingWidth * 0.65} ${vy(60)}

        M ${width - wingWidth * 0.70} ${vy(2)}
        Q ${width - wingWidth * 0.38} ${vy(15)}, ${width - tip} ${vy(39)}

        M ${width - wingWidth * 0.70} ${vy(2)}
        Q ${width - wingWidth * 0.40} ${vy(22)}, ${width - wingWidth * 0.27} ${vy(50)}

        M ${width - wingWidth * 0.70} ${vy(2)}
        Q ${width - wingWidth * 0.58} ${vy(20)}, ${width - wingWidth * 0.45} ${vy(55)}

        M ${width - wingWidth * 0.70} ${vy(2)}
        Q ${width - wingWidth * 0.68} ${vy(28)}, ${width - wingWidth * 0.65} ${vy(60)}
    `

    implicitHeight: designHeight
    layer.enabled: true
    layer.samples: 4

    ShapePath {
        fillColor: root.fillColor
        strokeColor: root.borderColor
        strokeWidth: root.borderWidth
        joinStyle: ShapePath.RoundJoin

        PathSvg {
            path: root.outlinePath
        }
    }

    ShapePath {
        fillColor: "transparent"
        strokeColor: root.boneColor
        strokeWidth: root.boneWidth
        capStyle: ShapePath.RoundCap

        PathSvg {
            path: root.bonesPath
        }
    }
}
