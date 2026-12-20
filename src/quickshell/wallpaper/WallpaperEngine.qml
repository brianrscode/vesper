pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"

// Pinta el fondo de cada monitor en la capa Background de layer-shell (sin swww/hyprpaper).
// Dos capas de imagen: la nueva carga en la inactiva y entra con un fundido.
Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bg
            required property ShellScreen modelData
            screen: modelData

            WlrLayershell.namespace: "vesper-wallpaper"
            WlrLayershell.layer: WlrLayer.Background
            focusable: false
            exclusionMode: ExclusionMode.Ignore
            color: Theme.base
            anchors { top: true; bottom: true; left: true; right: true }
            // Sin región de entrada: los clics pasan al compositor.
            mask: Region {}

            // true = la capa B es la visible.
            property bool showB: false
            property bool animate: false

            function show(path: string, withFade: bool): void {
                const incoming = showB ? layerA : layerB
                const current = showB ? layerB : layerA
                if (path === current.path && incoming.path === "") return
                animate = withFade
                incoming.pendingShow = true
                incoming.path = path
                // Una ruta vacía o una imagen ya cacheada no siempre emite statusChanged.
                if (path === "" || incoming.status === Image.Ready) incoming.reveal()
                else if (incoming.status === Image.Error) incoming.pendingShow = false
            }

            function swapTo(layer): void {
                showB = layer === layerB
                const outgoing = showB ? layerA : layerB
                if (!animate) {
                    layer.opacity = 1
                    outgoing.opacity = 0
                    outgoing.path = ""
                    return
                }
                fade.stop()
                fade.incoming = layer
                fade.outgoing = outgoing
                fade.start()
            }

            Connections {
                target: WallpaperService
                function onRestored(): void {
                    bg.show(WallpaperService.pathFor(bg.modelData.name), false)
                }
                function onChanged(screenName: string, path: string): void {
                    if (screenName === "all" || screenName === bg.modelData.name)
                        bg.show(path, true)
                }
            }

            Component.onCompleted: {
                // Monitor conectado después de arrancar: el estado ya está cargado.
                if (WallpaperService.ready) show(WallpaperService.pathFor(modelData.name), false)
            }

            component Layer: Image {
                property string path: ""
                property bool pendingShow: false
                function reveal(): void {
                    if (!pendingShow) return
                    pendingShow = false
                    bg.swapTo(this)
                }
                anchors.fill: parent
                opacity: 0
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                source: WallpaperService.fileUrl(path)
                sourceSize.width: bg.width * (bg.modelData.devicePixelRatio || 1)
                sourceSize.height: bg.height * (bg.modelData.devicePixelRatio || 1)
                // Si la imagen no carga (ruta borrada, formato roto) se queda el fondo actual.
                onStatusChanged: {
                    if (status === Image.Ready) reveal()
                    else if (status === Image.Error) pendingShow = false
                }
            }

            Layer { id: layerA }
            Layer { id: layerB; z: 1 }

            ParallelAnimation {
                id: fade
                property Layer incoming
                property Layer outgoing
                NumberAnimation { target: fade.incoming; property: "opacity"; to: 1; duration: 500; easing.type: Easing.InOutQuad }
                NumberAnimation { target: fade.outgoing; property: "opacity"; to: 0; duration: 500; easing.type: Easing.InOutQuad }
                onFinished: if (fade.outgoing) fade.outgoing.path = ""
            }
        }
    }
}
