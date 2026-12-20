import QtQuick
import Quickshell.Hyprland
import "../core"

Item {
    id: root
    property int revision: 0

    readonly property int maxWorkspaceIndex: {
        let maximum = 0;
        for (const workspace of Hyprland.workspaces.values || []) {
            if (workspace && workspace.id > maximum) maximum = workspace.id;
        }
        return maximum;
    }

    readonly property int focusedIndex:
        Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id - 1 : 0

    function activeIndexFor(outputName) {
        const monitor = (Hyprland.monitors.values || []).find(item => item.name === outputName);
        if (monitor && monitor.activeWorkspace) return monitor.activeWorkspace.id - 1;
        return focusedIndex;
    }

    function isOccupied(outputName, index) {
        const workspace = (Hyprland.workspaces.values || []).find(item => item.id === index + 1);
        if (!workspace) return false;
        if (outputName && workspace.monitor && workspace.monitor.name !== outputName) return false;
        return Boolean(workspace.toplevels && workspace.toplevels.values && workspace.toplevels.values.length > 0);
    }

    function focusWorkspace(index) {
        const id = index + 1;
        Compositor.hyprlandDispatch(`hl.dsp.focus({ workspace = ${id} })`, `workspace ${id}`);
    }

    Connections {
        target: Hyprland
        ignoreUnknownSignals: true
        function onRawEvent() { root.revision++; }
    }

    Connections {
        target: Hyprland.workspaces
        ignoreUnknownSignals: true
        function onValuesChanged() { root.revision++; }
    }
}
