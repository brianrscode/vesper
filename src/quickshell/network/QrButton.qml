pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../core"

// Botón cuadrado de 44 px del encabezado de Wi-Fi que abre el escáner de QR.
// Estados: normal (icono tenue), hover (fondo surfaceHigh) y abierto (`open`, en acento).
Rectangle {
    id: root

    property bool open: false
    signal clicked()

    readonly property bool hovered: mouse.containsMouse && enabled
    readonly property color iconColor: open ? Theme.primary : hovered ? Theme.text : Theme.subtext

    implicitWidth: 44
    implicitHeight: 44
    radius: 14
    color: open ? Qt.alpha(Theme.primary, 0.16) : hovered ? Theme.surfaceHigh : "transparent"
    border.width: open ? 1 : 0
    border.color: Qt.alpha(Theme.primary, 0.5)
    opacity: enabled ? 1 : 0.4

    Behavior on color { ColorAnimation { duration: 100 } }

    // Icono QR de 20 px dibujado a mano (mismo trazo de 2 px que los SVG del panel):
    // tres marcos de posición y unos módulos sueltos abajo a la derecha.
    Item {
        anchors.centerIn: parent
        width: 20
        height: 20

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: root.iconColor
                strokeWidth: 2
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin

                PathRectangle { x: 2; y: 2; width: 6; height: 6; radius: 1.5 }
                PathRectangle { x: 12; y: 2; width: 6; height: 6; radius: 1.5 }
                PathRectangle { x: 2; y: 12; width: 6; height: 6; radius: 1.5 }
            }
        }

        Repeater {
            // Módulos de 2.5 px en la esquina inferior derecha.
            model: [[11.5, 11.5], [16, 11.5], [13.75, 13.75], [11.5, 16], [16, 16]]

            Rectangle {
                required property var modelData
                x: modelData[0]
                y: modelData[1]
                width: 2.5
                height: 2.5
                radius: 0.6
                color: root.iconColor
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
