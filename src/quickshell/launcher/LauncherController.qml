import Quickshell
import Quickshell.Io
import "../core"

// Puerta de entrada externa del launcher: IPC (`vesper ipc call launcher toggle`).
Scope {
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            Mode.toggle("launcher")
        }
    }
}
