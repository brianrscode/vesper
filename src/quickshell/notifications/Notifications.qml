import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import "../core"

// TODO: Hacer que aparezcan las notificaciones de manera animada y que desaparezcan de manera animada. (Por ejemplo, que se deslicen desde la derecha y luego se deslicen hacia la derecha al desaparecer)
// TODO: Hacer que las notificaciones aparezcan en la pantalla que el usuario está usando actualmente, en lugar de siempre aparecer en la pantalla principal. (Esto puede requerir obtener información sobre la pantalla activa y ajustar la posición de las notificaciones en consecuencia)


Scope {
    id: root
    readonly property int notificationTimeout: 5000

    function toggle(): void { Mode.toggle("center") }

    IpcHandler {
        target: "notifications"

        function toggle(): void {
            root.toggle()
        }

        function toggleDnd(): void {
            NotificationsService.toggleDnd()
        }
    }

    PanelWindow {
        anchors { top: true; right: true }
        margins { top: 12; right: 12}

        implicitWidth: 380
        implicitHeight: Math.max(1, column.implicitHeight)

        color: "transparent"

        exclusionMode: ExclusionMode.Ignore

        ColumnLayout {
            id: column
            width: parent.width
            spacing: 10

            Repeater {
                model: NotificationsService.activeNotifications

                // NotificationItem is a custom QML component that represents a single notification.
                //    notification: modelData is a property binding that passes the current notification data to the NotificationItem.
                delegate: Rectangle {
                    id: card
                    required property var modelData

                    // Expanded cards stay open until the user dismisses them.
                    property bool expanded: false

                    Timer {
                        running: card.modelData.urgency !== NotificationUrgency.Critical && !card.expanded
                        interval: root.notificationTimeout
                        onTriggered: card.modelData.dismiss()
                    }

                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? layout.implicitHeight + 20 : 0
                    visible: !NotificationsService.dndEnabled
                        || card.modelData.urgency === NotificationUrgency.Critical
                    radius: 8
                    color: Theme.surface
                    border.width: 2
                    border.color: modelData.urgency === NotificationUrgency.Critical
                        ? Theme.danger : Theme.tertiary

                    // Cerrar notificaciones al hacer click
                    MouseArea {
                        anchors.fill: parent
                        // Si la notificación trae una acción "default", el clic la ejecuta
                        // (invoke() también la cierra si no es residente); si no, solo la cierra.
                        onClicked: {
                            const action = card.modelData.actions.find(a => a.identifier === "default")
                            if (action) action.invoke()
                            else card.modelData.dismiss()
                        }
                    }

                    // Fila interior
                    RowLayout {
                        id: layout
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10

                        Image {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            Layout.alignment: Qt.AlignTop
                            fillMode: Image.PreserveAspectFit
                            visible: source.toString() !== ""
                            source: card.modelData.image || card.modelData.appIcon || ""
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: card.modelData.summary
                                 color: Theme.primary
                                 font.family: Theme.fontMono
                                 font.pixelSize: Theme.fontMd
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                id: bodyText
                                Layout.fillWidth: true
                                visible: text !== ""
                                text: card.modelData.body
                                 color: Theme.text
                                 font.family: Theme.fontMono
                                 font.pixelSize: Theme.fontSm
                                wrapMode: Text.WordWrap
                                maximumLineCount: card.expanded ? 1000 : 2
                                elide: Text.ElideRight
                            }
                        }

                        NotificationExpandButton {
                            Layout.alignment: Qt.AlignTop
                            visible: card.expanded || bodyText.truncated
                            expanded: card.expanded
                            onToggled: card.expanded = !card.expanded
                        }
                    }

                }
            }
        }
    }

}
