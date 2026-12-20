import Quickshell
import Quickshell.Io
import "../core"

// Puerta de entrada externa del panel central: IPC (`qs ipc call center toggle`).
Scope {
    IpcHandler {
        target: "center"

        function toggle(): void {
            Mode.toggle("center")
        }
    }
}
