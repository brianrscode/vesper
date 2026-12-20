import Quickshell
import Quickshell.Io
import "../core"

// Puerta de entrada externa de los fondos de pantalla:
//   qs ipc call wallpaper toggle
//   qs ipc call wallpaper set <all|monitor> <ruta>
//   qs ipc call wallpaper get <monitor>
//   qs ipc call wallpaper clear <all|monitor>
Scope {
    // Crea el servicio al arrancar para que lea el estado y el engine restaure los fondos.
    readonly property bool ready: WallpaperService.ready

    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            Mode.toggle("wallpaper")
        }

        function set(screen: string, path: string): void {
            WallpaperService.setWallpaper(screen, path)
        }

        function get(screen: string): string {
            return WallpaperService.pathFor(screen)
        }

        function clear(screen: string): void {
            WallpaperService.clearWallpaper(screen)
        }
    }
}
