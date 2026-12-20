import Quickshell
import Quickshell.Io
import "../core"

// Puerta de entrada externa del power menu: `qs ipc call powermenu toggle`.
Scope {
    IpcHandler {
        target: "powermenu"

        function toggle(): void {
            Mode.toggle("powermenu")
        }
    }
}
