//@ pragma ShellId vesper
//@ pragma AppId vesper
//@ pragma UseQApplication

import Quickshell
import QtQuick
import "audio" as AudioSlice
import "brightness" as BrightnessSlice
import "bluetooth" as BluetoothSlice
import "caffeine" as CaffeineSlice
import "clipboard" as ClipboardSlice
import "center" as CenterSlice
import "launcher" as LauncherSlice
import "media" as MediaSlice
import "lockscreen" as LockscreenSlice
import "network" as NetworkSlice
import "nightlight" as NightLightSlice
import "notifications" as NotificationsSlice
import "osd" as OsdSlice
import "powermenu" as PowerMenuSlice
import "powerprofiles" as PowerProfilesSlice
import "screenshot" as ScreenshotSlice
import "settings" as SettingsSlice
import "shell" as ShellSlice
import "update" as UpdateSlice
import "wallpaper" as WallpaperSlice

// Equivalente a INSTALLED_APPS: la única lista de slices que arranca la shell.
// - Los *Controller son las puertas de entrada externas de cada slice (IPC / atajos).
// - Los slices puramente visuales (clock, battery, bluetooth, workspaces)
//   no se listan aquí: los muestran `bar/` y `shell/` cuando los necesitan.
Scope {
    WallpaperSlice.WallpaperEngine {}
    ShellSlice.Shell {}

    // Indicadores flotantes para pantalla completa. Las vistas se inyectan aquí para
    // que osd/ no importe otros slices.
    OsdSlice.FullscreenOsd {
        views: ({
            volume: volumeOsdView,
            brightness: brightnessOsdView
        })

        readonly property Component volumeOsdView: Component { AudioSlice.VolumeView {} }
        readonly property Component brightnessOsdView: Component { BrightnessSlice.BrightnessView {} }
    }

    AudioSlice.AudioController {}
    CaffeineSlice.CaffeineController {}
    BrightnessSlice.BrightnessController {}
    BluetoothSlice.BluetoothController {}
    ClipboardSlice.ClipboardController {}
    CenterSlice.CenterController {}
    LauncherSlice.LauncherController {}
    MediaSlice.MediaController {}
    LockscreenSlice.LockscreenController {}
    LockscreenSlice.IdleController {}
    NetworkSlice.NetworkController {}
    NightLightSlice.NightLightController {}
    NotificationsSlice.Notifications {}
    PowerMenuSlice.PowerMenuController {}
    PowerProfilesSlice.PowerProfilesController {}
    ScreenshotSlice.ScreenshotController {}
    SettingsSlice.SettingsController {}
    UpdateSlice.UpdateController {}
    WallpaperSlice.WallpaperController {}
}
