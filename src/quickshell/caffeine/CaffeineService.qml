pragma Singleton

import Quickshell
import QtQuick

// Solo estado: la inhibición vive en shell/Shell.qml, atada a su PanelWindow.
Singleton {
    id: root

    property bool enabled: false

    function toggle(): void {
        root.enabled = !root.enabled
    }
}
