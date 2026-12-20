pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../core"

// Estado de los fondos de pantalla: qué imagen tiene cada monitor (persistido) y la lista
// de imágenes de la carpeta con sus miniaturas. No conoce la UI ni Mode.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string defaultDir: home + "/Pictures/Wallpapers"
    readonly property string dir: Settings.wallpaperDir || defaultDir
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/vesper"
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || home + "/.cache") + "/vesper/wallpapers/thumbs"
    readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("thumbs.sh").toString().replace(/^file:\/\//, ""))

    // { nombreMonitor: ruta }
    property var paths: ({})
    property bool ready: false
    // Rutas de las imágenes de la carpeta, ordenadas por nombre.
    property var files: []
    // { ruta: miniatura }; sin entrada mientras la miniatura no exista.
    property var thumbs: ({})
    readonly property bool generating: generateProc.running

    // screenName "all" = todos los monitores.
    signal changed(string screenName, string path)
    signal restored()

    function pathFor(screenName: string): string {
        return paths[screenName] || ""
    }

    function setWallpaper(screenName: string, path: string): void {
        if (!screenName || !path) return
        const next = Object.assign({}, paths)
        if (screenName === "all") {
            for (const screen of Quickshell.screens) next[screen.name] = path
        } else {
            next[screenName] = path
        }
        paths = next
        save()
        changed(screenName, path)
    }

    function clearWallpaper(screenName: string): void {
        const next = Object.assign({}, paths)
        if (screenName === "all") {
            for (const key in next) delete next[key]
        } else {
            delete next[screenName]
        }
        paths = next
        save()
        changed(screenName, "")
    }

    // Relee la carpeta y genera en segundo plano las miniaturas que falten.
    function refresh(): void {
        listProc.pendingGenerate = true
        startList()
    }

    // URL file:// con cada segmento escapado (nombres con #, ?, espacios...).
    function fileUrl(path: string): string {
        return path === "" ? "" : "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    function nameOf(path: string): string {
        return path.slice(path.lastIndexOf("/") + 1)
    }

    function startList(): void {
        if (listProc.running) { listProc.again = true; return }
        listProc.running = true
    }

    function save(): void {
        mkdirProc.running = true
    }

    // FileView no crea directorios padre: se crea antes de escribir.
    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.stateDir]
        onExited: stateFile.setText(JSON.stringify(root.paths, null, 2) + "\n")
    }

    FileView {
        id: stateFile
        path: root.stateDir + "/wallpaper.json"
        atomicWrites: true
        printErrors: false

        onLoaded: {
            let parsed = {}
            try {
                const data = JSON.parse(text())
                if (data && typeof data === "object" && !Array.isArray(data)) {
                    for (const key in data) {
                        if (typeof data[key] === "string" && data[key] !== "") parsed[key] = data[key]
                    }
                }
            } catch (error) {
                parsed = {}
            }
            root.finishRestore(parsed)
        }
        onLoadFailed: root.finishRestore({})
    }

    function finishRestore(parsed): void {
        if (ready) return
        paths = parsed
        ready = true
        restored()
    }

    Process {
        id: listProc
        property bool again: false
        property bool pendingGenerate: false
        command: ["bash", root.scriptPath, "list", root.dir, root.cacheDir]

        stdout: StdioCollector {
            onStreamFinished: {
                const list = []
                const map = {}
                for (const line of this.text.split("\n")) {
                    if (line === "") continue
                    const tab = line.indexOf("\t")
                    const path = tab < 0 ? line : line.slice(0, tab)
                    const thumb = tab < 0 ? "" : line.slice(tab + 1)
                    list.push(path)
                    if (thumb !== "") map[path] = thumb
                }
                // Reasignar la lista recrea el carrusel: solo si cambió.
                if (list.join("\n") !== root.files.join("\n")) root.files = list
                root.thumbs = map
            }
        }

        onExited: {
            if (again) {
                again = false
                running = true
            } else if (pendingGenerate && !generateProc.running) {
                pendingGenerate = false
                if (root.files.some(path => !root.thumbs[path])) generateProc.running = true
            }
        }
    }

    Process {
        id: generateProc
        command: ["bash", root.scriptPath, "generate", root.dir, root.cacheDir]
        onExited: root.startList()
    }

    Component.onCompleted: startList()
    onDirChanged: if (ready) refresh()
}
