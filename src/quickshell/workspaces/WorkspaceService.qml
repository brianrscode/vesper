pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

Singleton {
    id: root

    readonly property bool isNiri: Compositor.isNiri
    readonly property bool isHyprland: Compositor.isHyprland

    property int niriMaxWorkspaceIndex: 0
    Loader {
        id: hyprlandLoader
        active: root.isHyprland
        source: "HyprlandBackend.qml"
    }
    readonly property var hyprland: hyprlandLoader.item
    readonly property int maxWorkspaceIndex: {
        return root.isHyprland && root.hyprland ? root.hyprland.maxWorkspaceIndex : niriMaxWorkspaceIndex;
    }
    property var activeIndicesByOutput: ({})
    property var occupiedByOutput: ({})
    property var existingByOutput: ({})

    property var workspaces: ({})
    property var windows: ({})

    function byId(list) {
        const result = {};
        if (!Array.isArray(list)) return result;

        for (const item of list) {
            if (item && item.id !== undefined) result[item.id] = item;
        }
        return result;
    }

    function parseArray(text) {
        const raw = String(text || "").trim();
        if (raw === "") return null;

        // Keep the JSON command readers resilient to diagnostic text on stdout.
        const start = raw.indexOf("[");
        const end = raw.lastIndexOf("]");
        if (start < 0 || end <= start) return null;

        try {
            return JSON.parse(raw.substring(start, end + 1));
        } catch (error) {
            return null;
        }
    }

    function activeIndexFor(outputName) {
        if (root.isHyprland && root.hyprland) {
            root.hyprland.revision;
            return root.hyprland.activeIndexFor(outputName);
        }
        if (outputName && activeIndicesByOutput[outputName] !== undefined)
            return activeIndicesByOutput[outputName];
        return 0;
    }

    function isOccupied(outputName, index) {
        if (root.isHyprland && root.hyprland) {
            root.hyprland.revision;
            return root.hyprland.isOccupied(outputName, index);
        }
        const outputMap = outputName ? occupiedByOutput[outputName] : null;
        return Boolean(outputMap && outputMap[index]);
    }

    function focusWorkspace(index) {
        if (index < 0) return;
        if (isHyprland && root.hyprland) {
            root.hyprland.focusWorkspace(index);
            return;
        }
        if (!isNiri) return;
        Quickshell.execDetached([
            "niri", "msg", "action", "focus-workspace", String(index + 1)
        ]);
    }

    function focusWorkspaceUp() {
        if (isHyprland && root.hyprland) {
            const current = root.hyprland.focusedIndex;
            focusWorkspace(Math.max(0, current - 1));
        } else if (isNiri) {
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace-up"]);
        }
    }

    function focusWorkspaceDown() {
        if (isHyprland && root.hyprland) {
            const current = root.hyprland.focusedIndex;
            focusWorkspace(Math.min(root.maxWorkspaceIndex, current + 1));
        } else if (isNiri) {
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace-down"]);
        }
    }

    function recompute() {
        const windowsWithWorkspace = {};
        for (const id in windows) {
            const window = windows[id];
            if (window && window.workspace_id !== undefined && window.workspace_id !== null)
                windowsWithWorkspace[window.workspace_id] = true;
        }

        const nextActive = {};
        const nextOccupied = {};
        const nextExisting = {};
        let maxIndex = 0;
        const focusedByOutput = {};
        const activeByOutput = {};
        const firstByOutput = {};

        for (const id in workspaces) {
            const workspace = workspaces[id];
            if (!workspace) continue;

            const index = Number(workspace.idx !== undefined ? workspace.idx : workspace.id) - 1;
            if (index < 0) continue;

            const output = workspace.output || "";
            if (!nextExisting[output]) nextExisting[output] = {};
            if (!nextOccupied[output]) nextOccupied[output] = {};

            nextExisting[output][index] = true;
            maxIndex = Math.max(maxIndex, index);
            if (firstByOutput[output] === undefined) firstByOutput[output] = index;

            if (workspace.active_window_id !== null && workspace.active_window_id !== undefined
                    || windowsWithWorkspace[workspace.id]) {
                nextOccupied[output][index] = true;
            }

            if (workspace.is_focused) focusedByOutput[output] = index;
            else if (workspace.is_active && activeByOutput[output] === undefined)
                activeByOutput[output] = index;
        }

        for (const output in firstByOutput) {
            nextActive[output] = focusedByOutput[output] !== undefined
                ? focusedByOutput[output]
                : (activeByOutput[output] !== undefined ? activeByOutput[output] : firstByOutput[output]);
        }

        root.niriMaxWorkspaceIndex = maxIndex;
        Compositor.niriFocusedOutput = "";
        for (const output in focusedByOutput) {
            Compositor.niriFocusedOutput = output;
            break;
        }
        root.activeIndicesByOutput = nextActive;
        root.occupiedByOutput = nextOccupied;
        root.existingByOutput = nextExisting;
    }

    function refresh() {
        refreshTimer.restart();
    }

    function handleEvent(event) {
        if (!event || typeof event !== "object") return;

        if (event.WorkspacesChanged) {
            workspaces = byId(event.WorkspacesChanged.workspaces || []);
        } else if (event.WindowsChanged) {
            windows = byId(event.WindowsChanged.windows || []);
        } else if (event.WindowOpenedOrChanged && event.WindowOpenedOrChanged.window) {
            const copy = Object.assign({}, windows);
            const window = event.WindowOpenedOrChanged.window;
            copy[window.id] = window;
            windows = copy;
        } else if (event.WindowClosed && event.WindowClosed.id !== undefined) {
            const copy = Object.assign({}, windows);
            delete copy[event.WindowClosed.id];
            windows = copy;
        } else if (event.WorkspaceActivated || event.WorkspaceActiveWindowChanged
                || event.WindowFocusChanged) {
            refresh();
            return;
        } else {
            return;
        }

        recompute();
    }

    Process {
        id: workspacesProcess
        running: false
        command: ["niri", "msg", "-j", "workspaces"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = root.parseArray(this.text);
                    if (list) {
                        root.workspaces = root.byId(list);
                        root.recompute();
                    }
                } catch (error) {
                }
            }
        }
    }

    Process {
        id: windowsProcess
        running: false
        command: ["niri", "msg", "-j", "windows"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = root.parseArray(this.text);
                    if (list) {
                        root.windows = root.byId(list);
                        root.recompute();
                    }
                } catch (error) {
                }
            }
        }
    }

    Process {
        id: eventStream
        running: root.isNiri
        command: ["niri", "msg", "--json", "event-stream"]

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => {
                try {
                    const text = line.trim();
                    if (text.length > 0) root.handleEvent(JSON.parse(text));
                } catch (error) {
                    console.warn("Could not parse Niri event:", error);
                }
            }
        }

        onExited: restartTimer.restart()
    }

    Timer {
        id: refreshTimer
        interval: 80
        repeat: false
        onTriggered: {
            workspacesProcess.running = false;
            windowsProcess.running = false;
            workspacesProcess.running = true;
            windowsProcess.running = true;
        }
    }

    Timer {
        id: restartTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (root.isNiri) eventStream.running = true;
        }
    }

    Component.onCompleted: {
        if (root.isNiri) refreshTimer.start();
    }
}
