pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import "../../core"

// Estilo "velas" de los workspaces (Figma B_style):
//   activo        -> vela encendida con resplandor ámbar
//   con ventanas  -> vela apagada
//   vacío         -> vela tenue (solo si Workspaces muestra los vacíos)
// Usa la interfaz de `widget` (Workspaces.qml): activeIndex, workspaceCount,
// isShown(), isOccupied(), focusWorkspace(), orientation.
Item {
    id: root

    property var widget: null
    readonly property int activeIndex: widget ? Number(widget.activeIndex) : -1
    readonly property bool isVertical: widget ? widget.orientation === "vertical" : false

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    Grid {
        id: layout
        anchors.centerIn: parent
        flow: root.isVertical ? Grid.TopToBottom : Grid.LeftToRight
        rows: root.isVertical ? -1 : 1
        columns: root.isVertical ? 1 : -1
        spacing: 4

        Repeater {
            model: root.widget ? root.widget.workspaceCount : 0

            delegate: Item {
                id: slot
                required property int index

                readonly property bool active: index === root.activeIndex
                readonly property bool occupied: root.widget ? root.widget.isOccupied(index) : false

                visible: root.widget ? root.widget.isShown(index) : false
                width: 30
                height: 38
                scale: mouse.pressed ? 0.92 : (mouse.containsMouse ? 1.08 : 1)

                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                // Resplandor de la llama (solo el activo).
                Rectangle {
                    x: 4
                    y: 2
                    width: 22
                    height: 22
                    radius: 11
                    color: Theme.warning
                    opacity: slot.active ? 0.35 : 0
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blur: 1.0
                        blurMax: 16
                        autoPaddingEnabled: true
                    }

                    Behavior on opacity { NumberAnimation { duration: 250 } }
                }

                Image {
                    anchors.centerIn: parent
                    source: Qt.resolvedUrl("../../assets/icons/workspaces/"
                        + (slot.occupied ? "candle_unlit.svg" : "candle_dim.svg"))
                    opacity: slot.active ? 0 : 1

                    Behavior on opacity { NumberAnimation { duration: 250 } }
                }

                Image {
                    anchors.centerIn: parent
                    source: Qt.resolvedUrl("../../assets/icons/workspaces/candle_lit.svg")
                    opacity: slot.active ? 1 : 0

                    Behavior on opacity { NumberAnimation { duration: 250 } }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.widget.focusWorkspace(slot.index)
                }
            }
        }
    }
}
