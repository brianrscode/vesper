import Quickshell
import Quickshell.Io

Scope {
    IpcHandler {
        target: "lockscreen"

        function lock(): void {
            Lockscreen.lock()
        }
    }
}
