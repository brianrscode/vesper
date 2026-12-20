import QtQuick
import Quickshell.Services.SystemTray

// Bar row with one icon per StatusNotifierItem; hidden when the tray is empty.
Row {
    spacing: 8
    visible: trayItems.count > 0

    Repeater {
        id: trayItems
        model: SystemTray.items

        TrayItem {
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
