import QtQuick
import "../core"

// Slider horizontal con riel delgado y perilla redonda (panel de audio).
// No conoce ningún servicio: recibe `value` y avisa con `moved`; quien lo usa decide
// qué actualizar. Nunca se asigna `value` desde aquí, para no romper el enlace externo.
Item {
    id: root

    property real value: 0
    property real maxValue: 1.0
    // Atenúa relleno y perilla (por ejemplo, cuando el canal está silenciado).
    property bool dimmed: false

    property int knobSize: 16
    property int trackHeight: 8
    property color fillColor: Theme.primary
    property color trackColor: Theme.sliderTrack
    property color borderColor: Theme.sliderBorder

    signal moved(real newValue)

    readonly property bool pressed: area.pressed
    readonly property real ratio: maxValue > 0 ? Math.max(0, Math.min(1, value / maxValue)) : 0

    implicitWidth: 200
    implicitHeight: 44

    // Riel: borde gris y fondo oscuro.
    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.trackHeight
        radius: height / 2
        color: root.trackColor
        border.color: root.borderColor
        border.width: 1

        // Relleno: llega hasta el borde derecho de la perilla.
        Rectangle {
            height: parent.height
            width: knob.x + knob.width
            radius: height / 2
            color: root.fillColor
            opacity: root.dimmed ? 0.4 : 1
        }
    }

    Rectangle {
        id: knob
        anchors.verticalCenter: parent.verticalCenter
        width: root.knobSize
        height: root.knobSize
        radius: width / 2
        x: root.ratio * (root.width - width)
        color: root.fillColor
        opacity: root.dimmed ? 0.4 : 1

        // Suaviza cambios externos (teclas, otra app); se desactiva al arrastrar.
        Behavior on x {
            enabled: !area.pressed
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        function update(mouseX: real): void {
            const usable = root.width - root.knobSize
            if (usable <= 0) return
            const position = Math.max(0, Math.min(1, (mouseX - root.knobSize / 2) / usable))
            root.moved(position * root.maxValue)
        }

        onPressed: mouse => update(mouse.x)
        onPositionChanged: mouse => { if (pressed) update(mouse.x) }
    }
}
