import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panel
            required property var modelData
            screen: modelData
            visible: SettingsService.open && SettingsService.targetScreen === modelData
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            anchors { top: true; left: true; right: true; bottom: true }
            mask: Region { item: clickCatcher }

            MouseArea {
                id: clickCatcher
                anchors.fill: parent
                onClicked: SettingsService.close()
            }

            Item {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -250
                width: 568
                height: 481
                z: 1

                MouseArea { anchors.fill: parent }

                SettingsView {
                    anchors.centerIn: parent
                }
            }
        }
    }
}
