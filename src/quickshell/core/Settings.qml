pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config")
        + "/vesper/settings.json"

    property var values: ({})
    property bool ready: false

    readonly property string avatarPath: typeof values.avatarPath === "string" ? values.avatarPath : ""
    readonly property string language: typeof values.language === "string" ? values.language : ""
    readonly property string wallpaperDir: typeof values.wallpaperDir === "string" ? values.wallpaperDir : ""
    readonly property string workspaceFace: typeof values.workspaceFace === "string" ? values.workspaceFace : ""
    readonly property string clockFace: typeof values.clockFace === "string" ? values.clockFace : ""
    // Última versión remota de la que ya se avisó (para no repetir la notificación).
    readonly property string lastNotifiedVersion: typeof values.lastNotifiedVersion === "string" ? values.lastNotifiedVersion : ""
    // Animación de murciélagos al desbloquear. Se guarda como "true"/"false"; activada por defecto.
    // Apagada por defecto hasta probarla en cada compositor.
    readonly property bool unlockAnimation: values.unlockAnimation === "true" || values.unlockAnimation === true
    // Último brillo usado por monitor: JSON como texto, {"identidad": porcentaje}.
    // Lo escribe y lo interpreta el slice brightness (BrightnessLogic.parseSavedMap).
    readonly property string displayBrightness: typeof values.displayBrightness === "string" ? values.displayBrightness : ""
    // Límite del historial del portapapeles (max-items de cliphist). Se guarda como texto;
    // si falta o no es una de las opciones, vale 750 (el valor por defecto de cliphist).
    readonly property var clipboardLimitOptions: [50, 100, 250, 500, 750, 1000]
    readonly property bool clipboardLimitSet: clipboardLimitOptions.indexOf(Number(values.clipboardLimit)) >= 0
    readonly property int clipboardLimit: clipboardLimitSet ? Number(values.clipboardLimit) : 750

    signal changed()

    function setValue(key: string, value: string): void {
        const next = Object.assign({}, values)
        next[key] = value
        values = next
        save()
        changed()
    }

    function save(): void {
        mkdir.running = true
    }

    Process {
        id: mkdir
        command: ["mkdir", "-p", root.path.slice(0, root.path.lastIndexOf("/"))]
        onExited: settingsFile.setText(JSON.stringify(root.values, null, 2) + "\n")
    }

    FileView {
        id: settingsFile
        path: root.path
        atomicWrites: true
        printErrors: false

        onLoaded: {
            let parsed = {}
            try {
                const data = JSON.parse(text())
                if (data && typeof data === "object" && !Array.isArray(data)) parsed = data
            } catch (error) {
                parsed = {}
            }
            root.values = parsed
            root.ready = true
            root.changed()
        }

        onLoadFailed: {
            root.values = {}
            root.ready = true
            root.changed()
        }
    }
}
