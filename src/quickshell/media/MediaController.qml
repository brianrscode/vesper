import Quickshell
import Quickshell.Io
import "../core"

// External entry point of the media player: IPC (`qs ipc call media toggle`)
// plus playback shortcuts for keybinds.
Scope {
    IpcHandler {
        target: "media"

        function toggle(): void {
            Mode.toggle("media")
        }

        function playPause(): void {
            MediaService.togglePlaying()
        }

        function next(): void {
            MediaService.next()
        }

        function previous(): void {
            MediaService.previous()
        }
    }
}
