import Quickshell
import Quickshell.Io
import "../core"

Scope {
    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            Mode.toggle("clipboard")
        }

        function clear(): void {
            ClipboardService.clear()
        }
    }
}
