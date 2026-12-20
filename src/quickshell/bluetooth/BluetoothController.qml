import Quickshell
import Quickshell.Io
import "../core"

// Puerta de entrada externa del panel Bluetooth: IPC (`qs ipc call bluetooth toggle`).
Scope {
    IpcHandler {
        target: "bluetooth"

        function toggle(): void {
            Mode.toggle("bluetooth")
        }

        function scan(): void {
            BluetoothService.toggleDiscovery()
        }
    }
}
