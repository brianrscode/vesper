pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import "../../core"

// Estilo de workspaces de Figma A_style:
// activo -> alas azules con resplandor; con ventanas -> alas claras; vacío -> alas tenues.
// Mantiene la interfaz que ya usa Workspaces.qml mediante la propiedad `widget`.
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
        rowSpacing: 4
        columnSpacing: 4

        Repeater {
            model: root.widget ? root.widget.workspaceCount : 0

            delegate: Item {
                id: slot
                required property int index

                readonly property bool active: index === root.activeIndex
                readonly property bool occupied: root.widget ? root.widget.isOccupied(index) : false

                visible: root.widget ? root.widget.isShown(index) : false
                width: 32
                height: 36
                scale: mouse.pressed ? 0.92 : (mouse.containsMouse ? 1.08 : 1)

                Behavior on scale {
                    NumberAnimation { duration: 200; easing.type: Easing.OutBack }
                }

                Rectangle {
                    x: 3
                    y: 5
                    width: 26
                    height: 26
                    radius: 13
                    color: Theme.primary
                    opacity: slot.active ? 0.22 : 0
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blur: 1.0
                        blurMax: 14
                        autoPaddingEnabled: true
                    }

                    Behavior on opacity { NumberAnimation { duration: 250 } }
                }

                Image {
                    anchors.centerIn: parent
                    source: Qt.resolvedUrl("../../assets/icons/workspaces/batFace/" + (slot.active
                        ? "workspace-active.svg"
                        : (slot.occupied ? "workspace-occupied.svg" : "workspace-empty.svg")))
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
