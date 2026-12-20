pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Captura por región con freeze. Orden del flujo:
//   1. grim congela el monitor con foco en un PNG temporal (antes de que exista selección).
//   2. El overlay QML dibuja la selección sobre ese PNG; no captura nada.
//   3. magick recorta el freeze con la geometría en píxeles de dispositivo.
//   4. Se guarda en la carpeta de capturas, se copia con wl-copy y se notifica.
// Todos los comandos van como listas de argumentos; ningún texto se interpola en un shell.
Singleton {
    id: root

    // true mientras el overlay de selección debe estar visible.
    property bool active: false
    // true desde que se pide el freeze hasta que termina el recorte/guardado.
    readonly property bool busy: root.stage !== ""
    property string freezePath: ""
    property string screenName: ""

    // Etapa interna del pipeline: "", "mkdir", "freeze", "selecting", "outdir", "crop", "copy".
    property string stage: ""
    property string outputPath: ""
    // Recorte para magick en píxeles de dispositivo: "WxH+X+Y".
    property string cropGeometry: ""

    readonly property string runtimeDir:
        (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/vesper/screenshot"
    readonly property string picturesDir:
        (Quickshell.env("XDG_PICTURES_DIR") || ((Quickshell.env("HOME") || "") + "/Pictures"))
        + "/Screenshots"

    // Paso 1: congela el monitor con foco. Ignora la orden si ya hay una captura en curso.
    function startRegion(): void {
        if (root.busy) return

        const screen = Mode.screenFor(null)
        if (!screen) {
            root.notifyError("no screen")
            return
        }

        root.screenName = screen.name
        root.freezePath = root.runtimeDir + "/freeze_"
            + Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmsszzz") + ".png"
        root.stage = "mkdir"
        mkdirProcess.command = ["mkdir", "-p", root.runtimeDir]
        mkdirProcess.running = true
    }

    // Cancela la selección y borra el freeze.
    function cancel(): void {
        if (root.stage !== "selecting") return
        root.finish()
    }

    // Paso 3: recorta el freeze. Coordenadas lógicas locales al overlay; imageW/imageH
    // es el tamaño real del PNG (píxeles de dispositivo) que leyó el overlay.
    function capture(x: real, y: real, w: real, h: real,
                     logicalW: real, logicalH: real,
                     imageW: int, imageH: int): void {
        if (root.stage !== "selecting") return
        if (w < 1 || h < 1 || logicalW <= 0 || logicalH <= 0 || imageW <= 0 || imageH <= 0) return

        // Escala píxel lógico → píxel de dispositivo (p. ej. 1.5 con escala fraccionaria).
        const sx = imageW / logicalW
        const sy = imageH / logicalH

        // Se redondean los bordes (no el tamaño) para no perder ni sumar una fila, y se
        // limita todo al tamaño de la imagen.
        const left = Math.max(0, Math.min(imageW, Math.round(x * sx)))
        const top = Math.max(0, Math.min(imageH, Math.round(y * sy)))
        const right = Math.max(0, Math.min(imageW, Math.round((x + w) * sx)))
        const bottom = Math.max(0, Math.min(imageH, Math.round((y + h) * sy)))
        const cropW = right - left
        const cropH = bottom - top
        if (cropW < 1 || cropH < 1) return

        // El overlay se cierra antes de procesar (aunque el recorte sale del freeze).
        root.active = false
        root.outputPath = root.picturesDir + "/Screenshot_"
            + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".png"
        root.cropGeometry = cropW + "x" + cropH + "+" + left + "+" + top
        root.stage = "outdir"
        mkdirProcess.command = ["mkdir", "-p", root.picturesDir]
        mkdirProcess.running = true
    }

    // Para el overlay: el PNG no se pudo cargar.
    function fail(detail: string): void {
        if (root.stage === "") return
        root.notifyError(detail)
        root.finish()
    }

    // Cierra el overlay, borra el freeze y deja el servicio listo para otra captura.
    function finish(): void {
        root.active = false
        if (root.freezePath !== "")
            Quickshell.execDetached(["rm", "-f", root.freezePath])
        root.freezePath = ""
        root.screenName = ""
        root.cropGeometry = ""
        root.stage = ""
    }

    function notifyError(detail: string): void {
        Quickshell.execDetached([
            "notify-send", "--app-name=Vesper", "--urgency=critical",
            I18n.t("screenshot.failed"),
            detail
        ])
    }

    function errorDetail(collector: var, tool: string, exitCode: int): string {
        const text = collector.text.trim()
        return text !== "" ? text : tool + ": exit " + exitCode
    }

    // mkdir del directorio temporal (antes del freeze) y del de destino (antes del recorte).
    Process {
        id: mkdirProcess
        stderr: StdioCollector { id: mkdirError }

        onExited: exitCode => {
            if (exitCode !== 0) {
                root.notifyError(root.errorDetail(mkdirError, "mkdir", exitCode))
                root.finish()
                return
            }
            if (root.stage === "mkdir") {
                root.stage = "freeze"
                freezeProcess.command = ["grim", "-o", root.screenName, "-l", "0", root.freezePath]
                freezeProcess.running = true
            } else if (root.stage === "outdir") {
                root.stage = "crop"
                cropProcess.command = [
                    "magick", root.freezePath,
                    "-crop", root.cropGeometry, "+repage",
                    root.outputPath
                ]
                cropProcess.running = true
            }
        }
    }

    // Paso 1: foto completa del monitor (-l 0 = PNG sin compresión, más rápido).
    Process {
        id: freezeProcess
        stderr: StdioCollector { id: freezeError }

        onExited: exitCode => {
            if (exitCode !== 0) {
                root.notifyError(root.errorDetail(freezeError, "grim", exitCode))
                root.finish()
                return
            }
            // Paso 2: con el freeze listo, el overlay se muestra y el usuario selecciona.
            root.stage = "selecting"
            root.active = true
        }
    }

    // Paso 3: recorte del freeze en píxeles de dispositivo.
    Process {
        id: cropProcess
        stderr: StdioCollector { id: cropError }

        onExited: exitCode => {
            if (exitCode !== 0) {
                root.notifyError(root.errorDetail(cropError, "magick", exitCode))
                root.finish()
                return
            }
            // El freeze ya no hace falta: se borra aquí y el resto trabaja con la captura.
            const saved = root.outputPath
            root.finish()
            root.stage = "copy"
            copyProcess.savedPath = saved
            // wl-copy lee la imagen por stdin: la redirección exige sh, con la ruta como "$1".
            copyProcess.command = ["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", saved]
            copyProcess.running = true
        }
    }

    // Paso 4: portapapeles y notificación.
    Process {
        id: copyProcess
        property string savedPath: ""
        stderr: StdioCollector { id: copyError }

        onExited: exitCode => {
            if (exitCode !== 0)
                console.warn("screenshot: wl-copy falló:", root.errorDetail(copyError, "wl-copy", exitCode))
            root.stage = ""
            root.notifySaved(copyProcess.savedPath)
        }
    }

    // Aviso con miniatura y ruta. notify-send -A espera la respuesta del usuario e imprime
    // el nombre de la acción; con "default" (clic en el aviso) se abre la carpeta.
    // Cada aviso tiene su propio Process para que esperar uno no bloquee otra captura.
    function notifySaved(path: string): void {
        notifyComponent.createObject(root, {
            folder: root.picturesDir,
            command: [
                "notify-send", "--app-name=Vesper",
                "--icon=" + path,
                "--action=default=" + I18n.t("screenshot.openFolder"),
                I18n.t("screenshot.saved"),
                path
            ]
        })
    }

    Component {
        id: notifyComponent

        Process {
            id: notifyProcess
            property string folder: ""
            stdout: StdioCollector { id: notifyOutput }

            // Arranca al crearse, cuando `command` y `folder` ya están asignados.
            Component.onCompleted: notifyProcess.running = true

            onExited: {
                if (notifyOutput.text.trim() === "default")
                    Quickshell.execDetached(["xdg-open", notifyProcess.folder])
                notifyProcess.destroy()
            }
        }
    }
}
