import Quickshell
import Quickshell.Io
import "../core"

// Puerta de entrada externa del slice de audio: atajos del compositor vía IPC.
//   qs ipc call audio toggle | volumeUp | volumeDown | toggleMute
// Vive aquí (y no en AudioService) para que el servicio solo maneje datos y no
// conozca la interfaz. shell.qml instancia este controller, así que el IpcHandler
// existe siempre, sin necesidad de "mantener vivo" ningún servicio.
Scope {
    IpcHandler {
        target: "audio"

        function toggle(): void {
            Mode.toggle("audio")
        }

        function toggleMute(): void {
            AudioService.setMuted(!AudioService.muted)
            Mode.showIndicator("volume")
        }

        function volumeUp(): void {
            // Subir el volumen estando en silencio también lo reactiva.
            AudioService.setMuted(false)
            AudioService.changeVolume(AudioService.volumeStep)
            Mode.showIndicator("volume")
        }

        function volumeDown(): void {
            AudioService.changeVolume(-AudioService.volumeStep)
            Mode.showIndicator("volume")
        }
    }
}
