.pragma library

// Lógica pura del portapapeles (fijados, dedupe y configuración de cliphist).
// Sin dependencias de QML para poder probarla con qmltestrunner.

var MAX_PINS = 10
var PREVIEW_WIDTH = 100

// Normaliza una entrada de pins.json; devuelve null si no es válida.
function normalizePin(value) {
    if (!value || typeof value !== "object" || Array.isArray(value)) return null
    if (typeof value.id !== "string" || value.id === "") return null
    const pin = {
        id: value.id,
        type: value.type,
        mime: typeof value.mime === "string" ? value.mime : "",
        pinnedAt: typeof value.pinnedAt === "number" ? value.pinnedAt : 0
    }
    if (value.type === "text") {
        if (typeof value.text !== "string") return null
        pin.text = value.text
        if (!pin.mime) pin.mime = "text/plain"
    } else if (value.type === "image") {
        if (typeof value.file !== "string" || value.file === "") return null
        pin.file = value.file
        pin.hash = typeof value.hash === "string" ? value.hash : ""
        pin.preview = typeof value.preview === "string" ? value.preview : ""
        if (!pin.mime) pin.mime = "image/png"
    } else {
        return null
    }
    return pin
}

// Interpreta pins.json. Un archivo vacío o ausente no es corrupto; un JSON inválido
// o que no sea un arreglo sí (el servicio guarda una copia .bak y empieza vacío).
function parsePins(text) {
    if (text === null || text === undefined || String(text).trim() === "")
        return { pins: [], corrupt: false }
    let data
    try {
        data = JSON.parse(String(text))
    } catch (error) {
        return { pins: [], corrupt: true }
    }
    if (!Array.isArray(data)) return { pins: [], corrupt: true }

    const pins = []
    const seen = {}
    for (const entry of data) {
        const pin = normalizePin(entry)
        if (!pin || seen[pin.id]) continue
        seen[pin.id] = true
        pins.push(pin)
    }
    return { pins: pins, corrupt: false }
}

function serializePins(pins) {
    return JSON.stringify(pins || [], null, 2) + "\n"
}

function canPin(pins, max) {
    return (pins || []).length < (max || MAX_PINS)
}

function sameContent(a, b) {
    if (a.type !== b.type) return false
    if (a.type === "text") return a.text === b.text
    return !!a.hash && a.hash === b.hash
}

// Fija o quita un elemento. Si `pin.id` ya está, lo quita; si no, lo añade al
// principio salvo que ya haya `max` fijados (full) o el mismo contenido ya esté fijado.
function togglePin(pins, pin, max) {
    const current = (pins || []).slice()
    const limit = max || MAX_PINS
    const index = current.findIndex(p => p.id === pin.id)
    if (index >= 0) {
        current.splice(index, 1)
        return { pins: current, changed: true, full: false }
    }
    if (current.some(p => sameContent(p, pin)))
        return { pins: current, changed: false, full: false }
    if (current.length >= limit)
        return { pins: current, changed: false, full: true }
    current.unshift(pin)
    return { pins: current, changed: true, full: false }
}

// Separa en puntos de código (como las runas de Go); el motor de QML no lo hace con
// Array.from, así que se unen a mano los pares sustitutos UTF-16.
function toRunes(text) {
    const runes = []
    for (let i = 0; i < text.length; i++) {
        const code = text.charCodeAt(i)
        if (code >= 0xD800 && code <= 0xDBFF && i + 1 < text.length) {
            const next = text.charCodeAt(i + 1)
            if (next >= 0xDC00 && next <= 0xDFFF) {
                runes.push(text.substring(i, i + 2))
                i++
                continue
            }
        }
        runes.push(text.charAt(i))
    }
    return runes
}

// Reproduce la vista previa de `cliphist list` para un texto: espacios colapsados
// y recorte a `width` caracteres (runas) con "…".
function cliphistPreview(text, width) {
    const limit = width || PREVIEW_WIDTH
    const collapsed = String(text).trim().split(/\s+/).filter(part => part !== "").join(" ")
    const runes = toRunes(collapsed)
    return runes.length > limit ? runes.slice(0, limit).join("") + "…" : collapsed
}

// Oculta del historial lo que ya está fijado. Texto: misma vista previa que cliphist
// (exacto para textos cortos; para textos de más de 100 caracteres compara el prefijo).
// Imágenes: mismo hash sha256 del contenido decodificado (`imageHashes`: id → hash).
function dedupeHistory(items, pins, imageHashes) {
    const list = items || []
    const pinned = pins || []
    if (pinned.length === 0) return list
    const hashes = imageHashes || {}
    const textPreviews = {}
    const pinHashes = {}
    for (const pin of pinned) {
        if (pin.type === "text") textPreviews[cliphistPreview(pin.text)] = true
        else if (pin.hash) pinHashes[pin.hash] = true
    }
    return list.filter(item => {
        if (item.isImage) {
            const hash = hashes[item.id]
            return !(hash && pinHashes[hash])
        }
        return !textPreviews[item.preview]
    })
}

// Imágenes del historial cuya vista previa (tamaño, formato, dimensiones) coincide con
// una imagen fijada: solo a esas hace falta calcularles el hash.
function imageHashCandidates(items, pins) {
    const previews = {}
    let any = false
    for (const pin of (pins || [])) {
        if (pin.type === "image" && pin.preview) {
            previews[pin.preview] = true
            any = true
        }
    }
    if (!any) return []
    return (items || []).filter(item => item.isImage && previews[item.preview])
}

// Escribe `max-items n` en el texto de la configuración de cliphist: reemplaza la línea
// existente o añade una al final. El resto de líneas (y comentarios) queda igual.
function setMaxItems(configText, n) {
    const text = configText === null || configText === undefined ? "" : String(configText)
    const line = "max-items " + n
    const pattern = /^\s*-{0,2}max-items(\s|=|$)/
    if (text === "") return line + "\n"

    const lines = text.split("\n")
    let replaced = false
    for (let i = 0; i < lines.length; i++) {
        if (pattern.test(lines[i])) {
            lines[i] = line
            replaced = true
        }
    }
    if (replaced) return lines.join("\n")
    return text + (text.endsWith("\n") ? "" : "\n") + line + "\n"
}

// Comandos de "Clear": solo el historial de cliphist y la selección actual.
// Los fijados viven aparte y nunca se tocan aquí.
function clearCommands() {
    return [["cliphist", "wipe"], ["wl-copy", "--clear"]]
}
