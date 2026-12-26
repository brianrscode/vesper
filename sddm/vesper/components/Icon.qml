import QtQuick
import QtQuick.Shapes

// Icono de trazo en una cuadrícula de 24×24 (trazos basados en Lucide, ISC).
// Se dibuja con Shape para poder colorearlo sin depender de fuentes de iconos.
Item {
    id: icon

    property string name
    property color color: "#e8e3ef"
    property real size: 16
    property real stroke: 2

    width: size
    height: size

    readonly property var paths: ({
        "monitor": "M4 3h16a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z M8 21h8 M12 17v4",
        "chevron-down": "M6 9l6 6l6-6",
        "moon": "M12 3a6 6 0 0 0 9 9a9 9 0 1 1-9-9z",
        "lock": "M5 11h14a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-7a2 2 0 0 1 2-2z M7 11V7a5 5 0 0 1 10 0v4",
        "eye": "M2.06 12.35a1 1 0 0 1 0-.7a10.75 10.75 0 0 1 19.88 0a1 1 0 0 1 0 .7a10.75 10.75 0 0 1-19.88 0z M9 12a3 3 0 1 0 6 0a3 3 0 1 0-6 0z",
        "eye-off": "M10.73 5.08a10.74 10.74 0 0 1 11.21 6.57a1 1 0 0 1 0 .7a10.75 10.75 0 0 1-1.45 2.49 M14.08 14.16a3 3 0 0 1-4.24-4.24 M17.48 17.5a10.75 10.75 0 0 1-15.42-5.15a1 1 0 0 1 0-.7a10.75 10.75 0 0 1 4.45-5.14 M2 2l20 20",
        "arrow-right": "M5 12h14 M12 5l7 7l-7 7",
        "users": "M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2 M5 7a4 4 0 1 0 8 0a4 4 0 1 0-8 0z M22 21v-2a4 4 0 0 0-3-3.87 M16 3.13a4 4 0 0 1 0 7.75",
        "check": "M20 6L9 17l-5-5",
        "plus": "M5 12h14 M12 5v14",
        "power": "M12 2v10 M18.4 6.6a9 9 0 1 1-12.77.04",
        "reboot": "M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8 M21 3v5h-5",
        "arrow-up": "M12 19V5 M5 12l7-7l7 7",
        "arrow-down": "M12 5v14 M19 12l-7 7l-7-7"
    })

    Shape {
        width: 24
        height: 24
        scale: icon.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: icon.color
            strokeWidth: icon.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg { path: icon.paths[icon.name] || "" }
        }
    }
}
