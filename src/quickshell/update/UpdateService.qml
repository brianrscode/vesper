pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Buscador de actualizaciones: compara version.txt con el último release de GitHub.
// - Primera comprobación ~1 min después de arrancar y luego cada 6 h (o `check()` a mano).
// - Avisa una sola vez por versión remota (se guarda en settings.json como lastNotifiedVersion).
// - `startUpdate()` abre una terminal que ejecuta install.sh del tag publicado con --update:
//   solo actualiza la shell (sin dependencias ni configuración del compositor).
Singleton {
    id: root

    readonly property string repo: "brianrscode/vesper"
    readonly property string apiUrl: "https://api.github.com/repos/" + repo + "/releases/latest"

    // Estado (`status`): "idle" | "checking" | "upToDate" | "available" | "unavailable".
    property string status: "idle"
    readonly property bool checking: checkProcess.running
    property string localVersion: ""
    property string remoteVersion: ""
    property string remoteTag: ""
    property string releaseUrl: ""
    property var lastChecked: null
    property string error: ""
    readonly property bool updateAvailable: localVersion !== "" && remoteVersion !== ""
        && compareVersions(remoteVersion, localVersion) > 0

    // Se activa desde UpdateController; así el singleton no consulta la red solo por existir.
    property bool started: false
    // Un único aviso en el log cuando no se puede consultar GitHub (sin release, sin red…).
    property bool warned: false

    // La interfaz (SettingsController) escucha esto para abrir la página "about".
    signal openRequested()

    function start(): void {
        started = true
    }

    function requestOpen(): void {
        openRequested()
    }

    // ---------- Lógica pura (sin efectos) ----------

    // Compara segmentos numéricos: 1 si a > b, -1 si a < b, 0 si son iguales.
    function compareVersions(a: string, b: string): int {
        const pa = String(a).trim().replace(/^v/, "").split(".")
        const pb = String(b).trim().replace(/^v/, "").split(".")
        const length = Math.max(pa.length, pb.length)
        for (let i = 0; i < length; i++) {
            const na = parseInt(pa[i] || "0", 10) || 0
            const nb = parseInt(pb[i] || "0", 10) || 0
            if (na > nb) return 1
            if (na < nb) return -1
        }
        return 0
    }

    // Solo se aceptan tags tipo v1.2.3 / 1.2: es lo único que se pasa a la terminal.
    function isValidTag(tag: string): bool {
        return /^v?[0-9]+(\.[0-9]+)*$/.test(String(tag))
    }

    // Respuesta de releases/latest → { tag, version, url } o null si no sirve.
    function parseRelease(text: string): var {
        let data = null
        try {
            data = JSON.parse(text)
        } catch (e) {
            return null
        }
        if (!data || typeof data !== "object" || typeof data.tag_name !== "string") return null
        if (!isValidTag(data.tag_name)) return null
        const fallback = "https://github.com/" + repo + "/releases/tag/" + data.tag_name
        const url = typeof data.html_url === "string" && data.html_url.indexOf("https://github.com/") === 0
            ? data.html_url : fallback
        return { tag: data.tag_name, version: data.tag_name.replace(/^v/, ""), url: url }
    }

    // Comando de actualización: el tag y el texto final van como argumentos posicionales,
    // nunca interpolados dentro del script.
    function installCommand(tag: string): var {
        return [
            "bash", "-lc",
            "curl -fsSL \"https://raw.githubusercontent.com/" + repo + "/$1/install.sh\" | bash -s -- --update --version \"$1\"; echo; read -rp \"$2\" _",
            "bash", tag, I18n.t("update.pressEnter")
        ]
    }

    // Comando para copiar a mano cuando no hay terminal disponible.
    function manualCommand(tag: string): string {
        return "curl -fsSL https://raw.githubusercontent.com/" + repo + "/" + tag
            + "/install.sh | bash -s -- --update --version " + tag
    }

    // Cómo pasarle un comando a cada terminal.
    function terminalArgs(terminal: string, command: var): var {
        const name = terminal.split("/").pop()
        if (name === "wezterm") return [terminal, "start", "--"].concat(command)
        if (name === "gnome-terminal") return [terminal, "--"].concat(command)
        if (name === "xdg-terminal-exec" || name === "kitty" || name === "foot") return [terminal].concat(command)
        return [terminal, "-e"].concat(command)
    }

    // ---------- Comprobación ----------

    function check(): void {
        if (checkProcess.running) return
        status = "checking"
        checkProcess.running = true
    }

    function finishCheck(exitCode: int): void {
        lastChecked = new Date()
        const release = exitCode === 0 ? parseRelease(checkOutput.text) : null
        if (!release) {
            // 404 (sin releases), sin red o respuesta rara: "no disponible", sin llenar el log.
            status = "unavailable"
            error = exitCode !== 0 ? "curl: exit " + exitCode : "invalid response"
            if (!warned) {
                warned = true
                console.warn("[update] no se pudo consultar el último release (" + error + ")")
            }
            return
        }

        error = ""
        remoteTag = release.tag
        remoteVersion = release.version
        releaseUrl = release.url
        status = updateAvailable ? "available" : "upToDate"
        if (updateAvailable) notifyOnce()
    }

    function notifyOnce(): void {
        // Sin settings cargados no se sabe si ya se avisó; se reintenta en la próxima comprobación.
        if (!Settings.ready || Settings.lastNotifiedVersion === remoteVersion) return
        Settings.setValue("lastNotifiedVersion", remoteVersion)
        notifyProcess.command = [
            "notify-send", "--app-name=Vesper",
            "--action=default=" + I18n.t("update.view"),
            I18n.t("update.notifyTitle"),
            I18n.t("update.notifyBody").replace("%1", remoteVersion)
        ]
        notifyProcess.running = true
    }

    function openReleaseNotes(): void {
        if (releaseUrl.indexOf("https://github.com/") === 0)
            Quickshell.execDetached(["xdg-open", releaseUrl])
    }

    // ---------- Actualización ----------

    function startUpdate(): void {
        if (!updateAvailable || !isValidTag(remoteTag) || terminalProcess.running) return
        terminalProcess.tag = remoteTag
        terminalProcess.running = true
    }

    function launchTerminal(terminal: string, tag: string): void {
        if (terminal === "") {
            Quickshell.execDetached([
                "notify-send", "--app-name=Vesper", "--urgency=critical",
                I18n.t("update.noTerminal"),
                manualCommand(tag)
            ])
            return
        }
        // Desacoplado: install.sh reinicia vesper y la terminal debe sobrevivir a eso.
        Quickshell.execDetached(terminalArgs(terminal, installCommand(tag)))
    }

    // ---------- version.txt ----------

    // Instalado: <dir>/version.txt junto a shell.qml. Desarrollo: raíz del repo (../../ de src/quickshell).
    // Dos FileView fijos (cambiar `path` dentro de onLoadFailed descarta la nueva lectura);
    // el instalado siempre gana sobre el de desarrollo.
    FileView {
        id: installedVersionFile
        property bool ok: false
        path: Quickshell.shellPath("version.txt")
        printErrors: false

        onLoaded: {
            ok = true
            root.localVersion = text().trim()
        }
    }

    FileView {
        path: Quickshell.shellPath("../../version.txt")
        printErrors: false

        onLoaded: {
            if (!installedVersionFile.ok) root.localVersion = text().trim()
        }
    }

    Timer {
        id: firstCheck
        interval: 60 * 1000
        running: root.started
        onTriggered: root.check()
    }

    Timer {
        interval: 6 * 60 * 60 * 1000
        running: root.started
        repeat: true
        onTriggered: root.check()
    }

    Process {
        id: checkProcess
        command: ["curl", "-fsSL", "--max-time", "10", "-H", "Accept: application/vnd.github+json", root.apiUrl]
        stdout: StdioCollector { id: checkOutput }
        stderr: StdioCollector {}
        onExited: exitCode => root.finishCheck(exitCode)
    }

    // notify-send con acción espera la respuesta; "default" = clic en el aviso.
    Process {
        id: notifyProcess
        stdout: StdioCollector { id: notifyOutput }
        onExited: {
            if (notifyOutput.text.trim() === "default") root.requestOpen()
        }
    }

    // Busca la primera terminal disponible: $TERMINAL, xdg-terminal-exec y una lista conocida.
    Process {
        id: terminalProcess
        property string tag: ""
        command: [
            "sh", "-c",
            "for t in \"$@\"; do [ -n \"$t\" ] && command -v \"$t\" >/dev/null 2>&1 && { printf '%s\\n' \"$t\"; exit 0; }; done; exit 1",
            "sh",
            Quickshell.env("TERMINAL") || "",
            "xdg-terminal-exec", "kitty", "foot", "alacritty", "wezterm", "ghostty", "konsole", "gnome-terminal", "xterm"
        ]
        stdout: StdioCollector { id: terminalOutput }
        onExited: root.launchTerminal(terminalOutput.text.trim(), tag)
    }
}
