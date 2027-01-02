import Quickshell
import Quickshell.Io
import QtQuick

Scope {
  id: root

  readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("ranking.py").toString().replace(/^file:\/\//, ""))
  property var scores: ({})
  property bool loaded: false
  property bool reloadPending: false

  Process {
    id: rankProcess
    command: ["python3", root.scriptPath, "--rank"]
    running: false

    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const parsed = JSON.parse(this.text);
          if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) throw new Error("invalid ranking");
          const valid = {};
          for (const key in parsed) {
            if (typeof key === "string" && key !== "" && typeof parsed[key] === "number"
                && Number.isFinite(parsed[key]) && parsed[key] >= 0) valid[key] = parsed[key];
          }
          root.scores = valid;
        } catch (error) {
          root.scores = {};
        }
        root.loaded = true;
      }
    }

    onExited: {
      rankProcess.running = false;
      if (root.reloadPending) root.startRank();
    }
  }

  function startRank() {
    if (rankProcess.running) return;
    root.reloadPending = false;
    rankProcess.running = true;
  }

  function load() {
    root.reloadPending = true;
    root.startRank();
  }

  // Registra el lanzamiento en un proceso independiente: cerrar el launcher destruye esta
  // vista (y sus Process) justo después de lanzar, así que un Process propio se perdía.
  // ranking.py bloquea el archivo, por lo que puede convivir con una lectura en curso.
  function logLaunch(entry) {
    const id = entry && typeof entry.id === "string" ? entry.id.trim() : "";
    if (!id) return;
    Quickshell.execDetached(["python3", root.scriptPath, "--log-launch", "--id", id]);
  }
}
