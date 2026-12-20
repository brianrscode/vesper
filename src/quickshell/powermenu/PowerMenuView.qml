pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../core"

// Power menu (frame "Powermenu" de Figma): cinco acciones en círculos de 50 px.
// Bloquear se emite como señal porque la lock screen es otro slice; la conecta
// shell/ModeRegistry.qml.
Item {
    id: root

    signal lockRequested()

    implicitWidth: 450
    implicitHeight: 170

    // hold: hay que mantener presionado `holdDuration` ms para confirmar.
    // Bloquear es inmediato: no se pierde nada y se deshace con la contraseña.
    readonly property var actions: [
        { id: "hibernate", icon: "hibernation_icon.svg", hold: true, color: Theme.warning },
        { id: "logout", icon: "logout_icon.svg", hold: true, color: Theme.warning },
        { id: "lock", icon: "lock_icon.svg", hold: false, color: Theme.primary },
        { id: "reboot", icon: "reboot_icon.svg", hold: true, color: Theme.danger },
        { id: "poweroff", icon: "white_power_icon.svg", hold: true, color: Theme.danger }
    ]

    readonly property int holdDuration: 1500

    // La acción va antes de Mode.close(): cerrar el modo destruye esta vista.
    function run(action: string): void {
        if (action === "hibernate") PowerMenuService.hibernate()
        else if (action === "logout") PowerMenuService.logout()
        else if (action === "lock") root.lockRequested()
        else if (action === "reboot") PowerMenuService.reboot()
        else if (action === "poweroff") PowerMenuService.poweroff()
        Mode.close()
    }

    Rectangle {
        anchors.fill: parent
        radius: 26
        color: Theme.base
    }

    Row {
        anchors.centerIn: parent
        spacing: 20

        Repeater {
            model: root.actions

            Rectangle {
                id: button
                required property var modelData

                width: 50
                height: 50
                radius: width / 2
                color: Theme.control

                Accessible.role: Accessible.Button
                Accessible.name: I18n.t("powermenu." + button.modelData.id)

                // Sin tamaño explícito: el SVG se dibuja a su tamaño nativo, como en el diseño.
                Image {
                    anchors.centerIn: parent
                    source: Qt.resolvedUrl("../assets/icons/powermenu/" + button.modelData.icon)
                }

                // 0..1: avance de la confirmación por mantener presionado.
                property real progress: 0

                // Anillo de confirmación: se dibuja en sentido horario desde arriba.
                Shape {
                    anchors.fill: parent
                    anchors.margins: -5
                    visible: button.progress > 0
                    layer.enabled: true
                    layer.samples: 4

                    ShapePath {
                        strokeColor: button.modelData.color
                        strokeWidth: 3
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap

                        PathAngleArc {
                            centerX: (button.width + 10) / 2
                            centerY: (button.height + 10) / 2
                            radiusX: (button.width + 10) / 2 - 1.5
                            radiusY: radiusX
                            startAngle: -90
                            sweepAngle: 360 * button.progress
                        }
                    }
                }

                // Llenado mientras se mantiene presionado; `finished` solo llega si se completa
                // (stop() no lo emite), así soltar antes nunca ejecuta la acción.
                NumberAnimation {
                    id: fill
                    target: button
                    property: "progress"
                    to: 1
                    onFinished: root.run(button.modelData.id)
                }

                // Al soltar antes de tiempo, el anillo vuelve rápido a cero.
                NumberAnimation {
                    id: drain
                    target: button
                    property: "progress"
                    to: 0
                    easing.type: Easing.OutCubic
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor

                    onPressed: {
                        if (!button.modelData.hold) return
                        drain.stop()
                        fill.duration = Math.max(1, root.holdDuration * (1 - button.progress))
                        fill.start()
                    }
                    onReleased: cancelHold()
                    onCanceled: cancelHold()
                    onClicked: if (!button.modelData.hold) root.run(button.modelData.id)

                    function cancelHold(): void {
                        if (!fill.running) return
                        fill.stop()
                        drain.duration = 250 * button.progress
                        drain.start()
                    }
                }
            }
        }
    }
}
