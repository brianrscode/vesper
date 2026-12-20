pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int nightTemperature: 4500
    readonly property int neutralTemperature: 6500
    property bool enabled: false

    function toggle() {
        setEnabled(!root.enabled)
    }

    function setEnabled(value) {
        root.enabled = value
        if (value && !backend.running) backend.running = true
        applyTimer.restart()
    }

    function applyTemperature(value) {
        temperatureProcess.command = [
            "gdbus", "call", "--session",
            "--dest", "rs.wl-gammarelay",
            "--object-path", "/",
            "--method", "org.freedesktop.DBus.Properties.Set",
            "rs.wl.gammarelay", "Temperature",
            "<uint16 " + value + ">"
        ]
        temperatureProcess.running = true
    }

    Process {
        id: backend
        command: ["wl-gammarelay-rs", "run"]
        running: false
    }

    Process {
        id: temperatureProcess
        running: false
    }

    Timer {
        id: applyTimer
        interval: 150
        repeat: false
        onTriggered: root.applyTemperature(root.enabled
            ? root.nightTemperature : root.neutralTemperature)
    }
}
