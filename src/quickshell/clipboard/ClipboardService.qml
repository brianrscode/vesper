pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "ClipboardLogic.js" as Logic

Singleton {
    id: root

    // Historial tal cual lo da `cliphist list`.
    property var items: []
    // Fijados (pins.json); viven fuera de cliphist, así "Clear" no los toca.
    property var pins: []
    property bool pinsReady: false
    // Hash sha256 de imágenes del historial (id de cliphist → hash), solo de las
    // candidatas a coincidir con una imagen fijada.
    property var imageHashes: ({})
    property var pendingPins: ({})
    property int revision: 0

    readonly property int maxPins: Logic.MAX_PINS
    // Historial sin lo que ya está fijado (un elemento fijado se muestra una sola vez).
    readonly property var history: Logic.dedupeHistory(root.items, root.pins, root.imageHashes)
    // Fijados con la misma forma que las entradas del historial, para reutilizar las filas.
    readonly property var pinnedItems: root.pins.map(pin => root.pinEntry(pin))

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state")
        + "/vesper/clipboard"
    readonly property string pinsPath: root.stateDir + "/pins.json"
    readonly property string pinsDir: root.stateDir + "/pins"
    // Misma ruta que usa cliphist por defecto (os.UserConfigDir), que es la que leen los
    // `wl-paste --watch cliphist store` del compositor.
    readonly property string cliphistConfigDir: (Quickshell.env("XDG_CONFIG_HOME") || root.home + "/.config")
        + "/cliphist"
    readonly property string cliphistConfigPath: root.cliphistConfigDir + "/config"
    property bool configWritePending: false

    // Se emite al intentar fijar con el máximo ya alcanzado.
    signal pinsFull()

    function refresh() {
        if (listProcess.running) return
        listProcess.running = true
    }

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    // Lanza un proceso pasando `input` por stdin (nunca interpolado en un comando) y llama
    // a `callback(exitCode, stdout)` al terminar. `collect` = esperar a que se cierre stdout.
    function run(command, input, callback, collect) {
        const job = jobComponent.createObject(root, {
            command: command,
            input: input === null || input === undefined ? "" : String(input),
            hasInput: input !== null && input !== undefined,
            collect: collect !== false,
            callback: callback || null
        })
        job.running = true
    }

    function pinEntry(pin) {
        const isImage = pin.type === "image"
        return {
            id: "pin:" + pin.id,
            pinId: pin.id,
            pinned: true,
            raw: "",
            isImage: isImage,
            extension: isImage ? String(pin.mime).replace(/^image\//, "") : "",
            preview: isImage ? (pin.preview || "") : Logic.cliphistPreview(pin.text),
            text: isImage ? "" : pin.text,
            file: isImage ? pin.file : "",
            mime: pin.mime
        }
    }

    function restore(item) {
        if (!item) return
        if (item.pinned) {
            if (item.isImage) {
                // Tipo y ruta como argumentos posicionales; el script es fijo.
                Quickshell.execDetached(["sh", "-c", "exec wl-copy --type \"$1\" < \"$2\"", "sh",
                    item.mime, item.file])
            } else {
                root.run(["wl-copy", "--type", "text/plain"], item.text, null, false)
            }
            return
        }
        const type = item.isImage ? ("image/" + item.extension) : "text/plain"
        const command = "printf '%s\\n' " + shellQuote(item.raw)
            + " | cliphist decode | wl-copy --type " + shellQuote(type)
        Quickshell.execDetached(["sh", "-c", command])
    }

    // Clic derecho: fija un elemento del historial o quita uno fijado.
    function togglePin(entry) {
        if (!entry || !root.pinsReady) return
        if (entry.pinned) {
            root.unpin(entry.pinId)
            return
        }
        if (!Logic.canPin(root.pins, root.maxPins)) {
            root.pinsFull()
            return
        }
        if (root.pendingPins[entry.raw]) return
        root.setPending(entry.raw, true)

        const id = Date.now().toString(36) + Math.random().toString(36).slice(2, 8)
        if (entry.isImage) {
            const file = root.pinsDir + "/" + id + "." + entry.extension
            // La línea de cliphist va por stdin; el destino, como argumento posicional.
            const script = "mkdir -p \"$(dirname \"$1\")\" && cliphist decode > \"$1.tmp\""
                + " && mv -f \"$1.tmp\" \"$1\" && sha256sum \"$1\""
            root.run(["sh", "-c", script, "sh", file], entry.raw + "\n", (code, out) => {
                root.setPending(entry.raw, false)
                if (code !== 0) {
                    Quickshell.execDetached(["rm", "-f", "--", file, file + ".tmp"])
                    return
                }
                root.addPin({
                    id: id,
                    type: "image",
                    file: file,
                    mime: "image/" + entry.extension,
                    pinnedAt: Date.now(),
                    hash: String(out).split(/\s+/)[0],
                    preview: entry.preview
                })
            })
        } else {
            root.run(["cliphist", "decode"], entry.raw + "\n", (code, out) => {
                root.setPending(entry.raw, false)
                if (code !== 0) return
                root.addPin({ id: id, type: "text", text: String(out), mime: "text/plain", pinnedAt: Date.now() })
            })
        }
    }

    function setPending(raw, value) {
        const next = Object.assign({}, root.pendingPins)
        if (value) next[raw] = true
        else delete next[raw]
        root.pendingPins = next
    }

    function addPin(pin) {
        const result = Logic.togglePin(root.pins, pin, root.maxPins)
        if (!result.changed) {
            // No se fijó (lleno o ya estaba): la imagen copiada sobra.
            if (pin.type === "image") Quickshell.execDetached(["rm", "-f", "--", pin.file])
            if (result.full) root.pinsFull()
            return
        }
        root.pins = result.pins
        root.savePins()
        root.refreshHashes()
    }

    function unpin(pinId) {
        const pin = root.pins.find(p => p.id === pinId)
        if (!pin) return
        root.pins = Logic.togglePin(root.pins, { id: pinId }, root.maxPins).pins
        root.savePins()
        if (pin.type === "image") Quickshell.execDetached(["rm", "-f", "--", pin.file])
    }

    function savePins() {
        root.run(["mkdir", "-p", root.pinsDir], null, () => pinsFile.setText(Logic.serializePins(root.pins)))
    }

    // Calcula el hash de las imágenes del historial que podrían ser una imagen fijada.
    function refreshHashes() {
        for (const item of Logic.imageHashCandidates(root.items, root.pins)) {
            if (root.imageHashes[item.id] !== undefined) continue
            const itemId = item.id
            root.run(["sh", "-c", "cliphist decode | sha256sum"], item.raw + "\n", (code, out) => {
                const next = Object.assign({}, root.imageHashes)
                next[itemId] = code === 0 ? String(out).split(/\s+/)[0] : ""
                root.imageHashes = next
            })
        }
    }

    // "Clear" solo vacía el historial de cliphist; los fijados quedan intactos.
    function clear() {
        for (const command of Logic.clearCommands())
            Quickshell.execDetached(command)
        items = []
        revision++
    }

    // Escribe `max-items` en la configuración de cliphist. Solo si el usuario eligió un
    // límite en Ajustes: si nunca lo tocó, no se crea ni se modifica el archivo.
    function applyLimit() {
        if (!Settings.ready || !Settings.clipboardLimitSet) return
        root.configWritePending = true
        configFile.reload()
    }

    function writeConfig(current) {
        if (!root.configWritePending) return
        root.configWritePending = false
        const next = Logic.setMaxItems(current, Settings.clipboardLimit)
        if (next === current) return
        root.run(["mkdir", "-p", root.cliphistConfigDir], null, () => configFile.setText(next))
    }

    Connections {
        target: Settings
        function onReadyChanged(): void { root.applyLimit() }
        function onClipboardLimitChanged(): void { root.applyLimit() }
        function onClipboardLimitSetChanged(): void { root.applyLimit() }
    }

    Component {
        id: jobComponent

        Process {
            id: job

            property string input: ""
            property bool hasInput: false
            property bool collect: true
            property var callback: null
            property int code: -1
            property bool exitedDone: false
            property bool streamDone: false

            function finish() {
                if (!job.exitedDone || (job.collect && !job.streamDone)) return
                const done = job.callback
                job.callback = null
                if (done) done(job.code, output.text)
                job.destroy()
            }

            stdinEnabled: job.hasInput
            stdout: StdioCollector {
                id: output
                onStreamFinished: {
                    job.streamDone = true
                    job.finish()
                }
            }

            onStarted: {
                if (!job.hasInput) return
                job.write(job.input)
                // Cerrar stdin para que el proceso reciba EOF.
                job.stdinEnabled = false
            }
            onExited: exitCode => {
                job.code = exitCode
                job.exitedDone = true
                job.finish()
            }
        }
    }

    FileView {
        id: pinsFile
        path: root.pinsPath
        atomicWrites: true
        printErrors: false

        onLoaded: {
            if (root.pinsReady) return
            const result = Logic.parsePins(text())
            if (result.corrupt) {
                // Se conserva el archivo dañado como .bak y se empieza sin fijados.
                console.warn("clipboard: pins.json dañado, copia en " + root.pinsPath + ".bak")
                root.run(["cp", "-f", "--", root.pinsPath, root.pinsPath + ".bak"], null, null)
            }
            root.pins = result.pins
            root.pinsReady = true
            root.refreshHashes()
        }

        onLoadFailed: root.pinsReady = true
    }

    FileView {
        id: configFile
        path: root.cliphistConfigPath
        atomicWrites: true
        printErrors: false

        onLoaded: root.writeConfig(text())
        onLoadFailed: error => {
            // Solo se crea el archivo si no existe; ante otros errores no se sobrescribe.
            if (error === FileViewError.FileNotFound) root.writeConfig("")
            else root.configWritePending = false
        }
    }

    Process {
        id: listProcess
        command: ["cliphist", "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                const next = []
                for (const line of String(text).split("\n")) {
                    if (!line) continue
                    const separator = line.indexOf("\t")
                    if (separator < 1) continue

                    const id = line.substring(0, separator)
                    const preview = line.substring(separator + 1)
                    const match = preview.match(/\[\[ binary data .* (png|jpe?g|webp|gif)/i)
                    next.push({
                        id: id,
                        raw: line,
                        preview: preview,
                        isImage: !!match,
                        extension: match ? match[1].toLowerCase().replace("jpg", "jpeg") : ""
                    })
                }
                root.items = next
                root.revision++
                root.refreshHashes()
            }
        }

        onExited: listProcess.running = false
    }

    Component.onCompleted: {
        refresh()
        applyLimit()
    }
}
