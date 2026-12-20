pragma Singleton

import Quickshell.Services.Notifications
import Quickshell
import QtQuick

Singleton {
    id: root

    ListModel {
        id: history
    }

    readonly property alias historyModel: history
    readonly property var activeNotifications: server.trackedNotifications
    property bool dndEnabled: false

    function toggleDnd(): void {
        dndEnabled = !dndEnabled
    }

    NotificationServer {
        id: server
        actionsSupported: true
        bodySupported: true
        imageSupported: true

        onNotification: notification => {
            history.insert(0, {
                summary: notification.summary,
                body: notification.body,
                appName: notification.appName,
                urgency: notification.urgency,
                time: Qt.formatTime(new Date(), "hh:mm")
            })
            notification.tracked = true
        }
    }

    function clearHistory(): void {
        history.clear()
    }
}
