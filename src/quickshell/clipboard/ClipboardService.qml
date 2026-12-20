pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var items: []
    property int revision: 0

    function refresh() {
        if (listProcess.running) return
        listProcess.running = true
    }

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    function restore(item) {
        if (!item) return
        const type = item.isImage ? ("image/" + item.extension) : "text/plain"
        const command = "printf '%s\\n' " + shellQuote(item.raw)
            + " | cliphist decode | wl-copy --type " + shellQuote(type)
        Quickshell.execDetached(["sh", "-c", command])
    }

    function clear() {
        Quickshell.execDetached(["cliphist", "wipe"])
        Quickshell.execDetached(["wl-copy", "--clear"])
        items = []
        revision++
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
            }
        }

        onExited: listProcess.running = false
    }

    Component.onCompleted: refresh()
}
