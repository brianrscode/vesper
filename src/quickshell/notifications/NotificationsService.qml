pragma Singleton

import Quickshell.Services.Notifications
import Quickshell
import QtQuick
import "NotificationsLogic.js" as NotificationsLogic

Singleton {
    id: root

    ListModel {
        id: history
    }

    readonly property alias historyModel: history
    // Solo se guardan las últimas notificaciones en memoria (sin persistir), así una
    // aplicación ruidosa no acumula memoria indefinidamente.
    readonly property int historyLimit: 100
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
            NotificationsLogic.trimHistory(history, root.historyLimit)
            notification.tracked = true
        }
    }

    function clearHistory(): void {
        history.clear()
    }
}
