import QtQuick
import "../audio" as AudioSlice
import "../brightness" as BrightnessSlice
import "../bluetooth" as BluetoothSlice
import "../clipboard" as ClipboardSlice
import "../center" as CenterSlice
import "../launcher" as LauncherSlice
import "../lockscreen" as LockscreenSlice
import "../media" as MediaSlice
import "../network" as NetworkSlice
import "../powermenu" as PowerMenuSlice
import "../wallpaper" as WallpaperSlice

// Registro único de modos: la "lista de apps instaladas" de la isla.
// Para añadir un modo nuevo: declarar su vista (Component) y una entrada en `modes`.
// La clave es el nombre con el que los slices lo piden: Mode.show("volume").
//
// Campos de cada modo:
//   view      Component con el contenido. Declara su propio implicitWidth/implicitHeight.
//   shape     "pill" (extremos redondos), "card" (esquinas suaves) o "bare" (sin fondo ni borde).
//   top       Distancia al borde superior en px, o "center" para centrarse en la barra.
//   focus     "ondemand" o "exclusive": cómo pide el foco de teclado.
//   modal     true: un clic fuera lo cierra (paneles interactivos). false: no captura clics fuera.
//   autoClose Milisegundos para cerrarse solo (útil para los indicadores de volumen/brillo).
QtObject {
    readonly property Component volumeView: Component { AudioSlice.VolumeView {} }
    readonly property Component audioView: Component { AudioSlice.AudioPanelView {} }
    readonly property Component brightnessView: Component { BrightnessSlice.BrightnessView {} }
    readonly property Component displaysView: Component { BrightnessSlice.DisplaysPanelView {} }
    readonly property Component bluetoothView: Component { BluetoothSlice.BluetoothView {} }
    readonly property Component clipboardView: Component { ClipboardSlice.ClipboardView {} }
    readonly property Component centerView: Component { CenterSlice.CenterPanelView {} }
    readonly property Component networkView: Component { NetworkSlice.NetworkView {} }
    readonly property Component launcherView: Component { LauncherSlice.Launcher {} }
    readonly property Component mediaView: Component { MediaSlice.MediaView {} }
    readonly property Component wallpaperView: Component { WallpaperSlice.WallpaperView {} }
    // Bloquear se conecta aquí porque powermenu no puede importar el slice lockscreen.
    readonly property Component powerMenuView: Component {
        PowerMenuSlice.PowerMenuView {
            onLockRequested: LockscreenSlice.Lockscreen.lock()
        }
    }

    readonly property var modes: ({
        volume: {
            view: volumeView, shape: "pill", top: "center",
            focus: "ondemand", modal: false, autoClose: 1800
        },
        brightness: {
            view: brightnessView, shape: "pill", top: "center",
            focus: "ondemand", modal: false, autoClose: 1800
        },
        // Panel con un slider por monitor; se abre desde la píldora de brillo.
        displays: {
            view: displaysView, shape: "card", top: 10,
            focus: "ondemand", modal: true, autoClose: 0
        },
        audio: {
            view: audioView, shape: "bare", top: 10,
            focus: "ondemand", modal: true, autoClose: 0
        },
        bluetooth: {
            view: bluetoothView, shape: "bare", top: 10,
            focus: "ondemand", modal: true, autoClose: 0
        },
        clipboard: {
            view: clipboardView, shape: "bare", top: 10,
            focus: "exclusive", modal: true, autoClose: 0
        },
        center: {
            view: centerView, shape: "card", top: 10,
            focus: "ondemand", modal: true, autoClose: 0
        },
        network: {
            view: networkView, shape: "bare", top: 10,
            focus: "ondemand", modal: true, autoClose: 0
        },
        media: {
            view: mediaView, shape: "card", top: 10,
            focus: "ondemand", modal: true, autoClose: 0
        },
        launcher: {
            view: launcherView, shape: "bare", top: 0,
            focus: "exclusive", modal: true, autoClose: 0
        },
        wallpaper: {
            view: wallpaperView, shape: "bare", top: 10,
            focus: "exclusive", modal: true, autoClose: 0
        },
        powermenu: {
            view: powerMenuView, shape: "bare", top: 10,
            focus: "exclusive", modal: true, autoClose: 0
        }
    })
}
