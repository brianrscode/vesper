.pragma library

// Lógica pura del brillo por monitor: sin Process ni QML, para poder probarla con
// qmltestrunner (tests/qml/tst_brightness.qml). BrightnessService la usa para interpretar
// la salida de brightnessctl y ddcutil, decidir qué pantalla ajustar y qué escribir.

// Paneles internos de portátil: su brillo se controla por la luz de fondo (brightnessctl).
function isInternalConnector(name) {
    return /^(eDP|LVDS|DSI)(-|$)/.test(String(name || ""))
}

// "card1-HDMI-A-1" -> "HDMI-A-1" (el nombre que usa Quickshell.screens y el compositor).
function connectorName(drmConnector) {
    const text = String(drmConnector || "").trim()
    const match = /^card\d+-(.+)$/.exec(text)
    return match ? match[1] : text
}

// Convierte un nivel 0..1 en porcentaje entero.
function toPercent(level) {
    return Math.round(Number(level) * 100)
}

// Salida de `brightnessctl -l -m -c backlight`: una línea por dispositivo con
// "dispositivo,clase,actual,porcentaje,máximo", por ejemplo "amdgpu_bl1,backlight,26214,40%,65535".
function parseBrightnessctlList(text) {
    const result = []
    const lines = String(text || "").split("\n")
    for (let i = 0; i < lines.length; i++) {
        const parts = lines[i].trim().split(",")
        if (parts.length < 5 || parts[0] === "") continue
        if (parts[1] !== "backlight") continue
        const current = parseInt(parts[2], 10)
        const max = parseInt(parts[4], 10)
        if (!isFinite(current) || !isFinite(max) || max <= 0) continue
        result.push({ device: parts[0], current: current, max: max })
    }
    return result
}

// Salida de `ddcutil detect --brief`. Cada bloque empieza en la columna 0 con
// "Display N", "Invalid display" o "Phantom display" y sigue con líneas sangradas
// "I2C bus:", "DRM connector:" y "Monitor:" (fabricante:modelo:serie).
// Los "Phantom display" son duplicados de otro conector y se descartan.
function parseDdcDetect(text) {
    const result = []
    let current = null

    function flush() {
        if (current && !current.phantom) {
            delete current.phantom
            result.push(current)
        }
        current = null
    }

    const lines = String(text || "").split("\n")
    for (let i = 0; i < lines.length; i++) {
        const line = lines[i]
        const header = /^(Display\s+(\d+)|Invalid display|Phantom display)\b/.exec(line)
        if (header) {
            flush()
            current = {
                displayNumber: header[2] !== undefined ? parseInt(header[2], 10) : 0,
                valid: header[2] !== undefined,
                phantom: /^Phantom/.test(header[1]),
                bus: -1,
                connector: "",
                mfg: "",
                model: "",
                serial: ""
            }
            continue
        }
        if (!current) continue

        const bus = /^\s+I2C bus:\s+\/dev\/i2c-(\d+)/.exec(line)
        if (bus) { current.bus = parseInt(bus[1], 10); continue }

        const drm = /^\s+DRM connector:\s+(\S+)/.exec(line)
        if (drm) { current.connector = connectorName(drm[1]); continue }

        const monitor = /^\s+Monitor:\s*(.*)$/.exec(line)
        if (monitor) {
            const fields = monitor[1].trim().split(":")
            current.mfg = (fields[0] || "").trim()
            current.model = (fields[1] || "").trim()
            current.serial = fields.slice(2).join(":").trim()
        }
    }
    flush()
    return result
}

// Salida de `ddcutil getvcp 10 --brief`: "VCP 10 C <actual> <máximo>".
function parseGetVcp(text) {
    const match = /VCP\s+10\s+C\s+(\d+)\s+(\d+)/i.exec(String(text || ""))
    if (!match) return null
    const current = parseInt(match[1], 10)
    const max = parseInt(match[2], 10)
    if (max <= 0) return null
    return { current: current, max: max }
}

// Identidad estable de un monitor para recordar su brillo entre conexiones.
// DDC: fabricante:modelo:serie del EDID; sin número de serie se añade el conector
// para no mezclar dos monitores iguales. Luz de fondo: el nombre del dispositivo.
function ddcIdentity(entry) {
    const base = "ddc:" + [entry.mfg || "", entry.model || "", entry.serial || ""].join(":")
    return entry.serial ? base : base + "@" + (entry.connector || "")
}

function backlightIdentity(device) {
    return "backlight:" + String(device || "")
}

// Junta luces de fondo, monitores DDC y pantallas de Quickshell en una lista de pantallas:
//   { name, kind: "backlight"|"ddc"|"none", device, ddcDisplay, bus, model, identity, available }
// `name` es el conector ("eDP-1", "HDMI-A-1"). Las pantallas sin control de brillo
// aparecen con available: false para que el panel pueda explicar por qué.
// Se ordena según el orden de `screenNames`; lo que no es una pantalla activa va al final.
function buildDisplays(backlights, ddcEntries, screenNames) {
    const screens = Array.isArray(screenNames) ? screenNames : []
    const internalScreens = screens.filter(isInternalConnector)
    const used = {}
    const result = []

    const lights = Array.isArray(backlights) ? backlights : []
    for (let i = 0; i < lights.length; i++) {
        const name = internalScreens[i] || lights[i].device
        if (used[name]) continue
        used[name] = true
        result.push({
            name: name, kind: "backlight", device: lights[i].device,
            ddcDisplay: 0, bus: -1, model: "",
            identity: backlightIdentity(lights[i].device), available: true
        })
    }

    const entries = Array.isArray(ddcEntries) ? ddcEntries : []
    for (let i = 0; i < entries.length; i++) {
        const entry = entries[i]
        const name = entry.connector || ("ddc-" + (entry.displayNumber || i))
        if (used[name]) continue
        // Un panel interno sin DDC/CI (lo normal) ya lo cubre la luz de fondo.
        if (!entry.valid && isInternalConnector(name)) continue
        used[name] = true
        result.push({
            name: name, kind: "ddc", device: "",
            ddcDisplay: entry.valid ? entry.displayNumber : 0, bus: entry.bus,
            model: entry.model || "",
            identity: ddcIdentity({
                mfg: entry.mfg, model: entry.model, serial: entry.serial, connector: name
            }),
            available: entry.valid && (entry.bus >= 0 || entry.displayNumber > 0)
        })
    }

    for (let i = 0; i < screens.length; i++) {
        const name = screens[i]
        if (!name || used[name]) continue
        used[name] = true
        result.push({
            name: name, kind: "none", device: "", ddcDisplay: 0, bus: -1, model: "",
            identity: "screen:" + name, available: false
        })
    }

    const order = name => {
        const index = screens.indexOf(name)
        return index < 0 ? screens.length : index
    }
    return result
        .map((display, index) => ({ display: display, index: index }))
        .sort((a, b) => (order(a.display.name) - order(b.display.name)) || (a.index - b.index))
        .map(item => item.display)
}

// Clave para saber si la lista de pantallas cambió de verdad (no solo se volvió a detectar).
function displaysKey(displays) {
    return JSON.stringify((displays || []).map(d => [
        d.name, d.kind, d.device, d.ddcDisplay, d.bus, d.identity, d.available
    ]))
}

// Pantalla a ajustar: la preferida (la enfocada) si tiene control de brillo;
// si no, la primera disponible. "" si no hay ninguna.
function pickTarget(displays, preferredName) {
    const list = displays || []
    for (let i = 0; i < list.length; i++) {
        if (list[i].available && list[i].name === preferredName) return list[i].name
    }
    for (let i = 0; i < list.length; i++) {
        if (list[i].available) return list[i].name
    }
    return ""
}

// Comando para escribir el brillo (nivel 0..1). DDC: por bus I2C, que es más rápido y
// estable que el número de display (cambia al conectar/desconectar); --noverify evita
// releer el valor tras cada escritura.
function writeCommand(display, level, ddcMax) {
    if (!display) return []
    if (display.kind === "backlight")
        return ["brightnessctl", "-d", display.device, "set", toPercent(level) + "%"]
    if (display.kind === "ddc") {
        const raw = String(Math.round(Number(level) * (ddcMax > 0 ? ddcMax : 100)))
        return ddcTarget(display).concat(["--noverify", "setvcp", "10", raw])
    }
    return []
}

function readCommand(display) {
    if (!display) return []
    if (display.kind === "backlight") return ["brightnessctl", "-d", display.device, "-m"]
    if (display.kind === "ddc") return ddcTarget(display).concat(["getvcp", "10", "--brief"])
    return []
}

function ddcTarget(display) {
    return display.bus >= 0
        ? ["ddcutil", "--bus", String(display.bus)]
        : ["ddcutil", "--display", String(display.ddcDisplay)]
}

// Cola de escrituras de tamaño 1. Estado: { busy, pending } (pending null = nada).
// Si hay una escritura en curso, el nuevo valor reemplaza al pendiente; si no, se empieza ya.
// `start` es el valor a escribir ahora (null = no lanzar nada).
function requestWrite(state, value) {
    if (state && state.busy) return { busy: true, pending: value, start: null }
    return { busy: true, pending: null, start: value }
}

// Al terminar una escritura: se lanza el último valor pendiente, o la cola queda libre.
function finishWrite(state) {
    if (state && state.pending !== null && state.pending !== undefined)
        return { busy: true, pending: null, start: state.pending }
    return { busy: false, pending: null, start: null }
}

// Mapa guardado "identidad -> porcentaje" (Settings.displayBrightness, texto JSON).
// Tolera JSON roto y descarta entradas que no sean números; limita a 1..100.
function parseSavedMap(text) {
    let data = null
    try {
        data = JSON.parse(String(text || ""))
    } catch (error) {
        return {}
    }
    const result = {}
    if (!data || typeof data !== "object" || Array.isArray(data)) return result
    const keys = Object.keys(data)
    for (let i = 0; i < keys.length; i++) {
        const value = data[keys[i]]
        if (keys[i] === "" || typeof value !== "number" || !isFinite(value)) continue
        result[keys[i]] = clampPercent(value)
    }
    return result
}

function serializeSavedMap(map) {
    const clean = {}
    const keys = Object.keys(map || {}).sort()
    for (let i = 0; i < keys.length; i++) {
        const value = map[keys[i]]
        if (typeof value === "number" && isFinite(value)) clean[keys[i]] = clampPercent(value)
    }
    return JSON.stringify(clean)
}

function withSaved(map, identity, percent) {
    const next = Object.assign({}, map || {})
    next[identity] = clampPercent(percent)
    return next
}

function clampPercent(value) {
    return Math.max(1, Math.min(100, Math.round(Number(value))))
}
