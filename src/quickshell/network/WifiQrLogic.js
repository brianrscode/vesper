.pragma library

// Lectura del texto de un código QR de Wi-Fi (formato "WIFI:" de ZXing/Android/iOS):
//   WIFI:T:WPA;S:Mi red;P:clave;H:false;;
// Campos separados por ";" sin escapar, cada uno "CLAVE:valor". Dentro de los valores,
// "\" escapa el carácter siguiente (\\ \; \, \: \").
//
// parseWifiQr(text) devuelve null si el texto no es una red Wi-Fi utilizable, o
//   { ssid, password, security, hidden }
// con security en mayúsculas ("WPA", "WEP", "SAE"…) o "nopass" para redes abiertas.
//
// Decisiones:
//   - El prefijo "WIFI:" no distingue mayúsculas; el orden de los campos es libre y el
//     ";;" final es opcional. Las claves de campo tampoco distinguen mayúsculas.
//   - Sin T: es "nopass" si no hay contraseña y "WPA" si la hay. Con "nopass" la
//     contraseña se ignora.
//   - Las redes WPA2-Enterprise (T con "EAP" o campos E:/A:/I:/PH2:) devuelven null:
//     necesitan identidad y certificados que `nmcli device wifi connect` no recibe.
//   - Comillas: algunos generadores envuelven S o P en comillas dobles; se quitan solo si
//     el valor empieza y termina en una comilla sin escapar. "\"" sigue siendo literal.
//   - Un SSID vacío devuelve null. Si un campo se repite, gana el primero.

const ENTERPRISE_FIELDS = ["E", "A", "I", "PH2"]

// Separa por `separator` sin escapar. Conserva las barras: se quitan después, al leer
// cada valor, para poder distinguir una comilla escapada de una que envuelve.
function splitUnescaped(text, separator) {
    const parts = []
    let current = ""
    for (let i = 0; i < text.length; i++) {
        const c = text[i]
        if (c === "\\" && i + 1 < text.length) {
            current += c + text[i + 1]
            i++
            continue
        }
        if (c === separator) {
            parts.push(current)
            current = ""
            continue
        }
        current += c
    }
    parts.push(current)
    return parts
}

// Índice del primer `:` sin escapar, o -1.
function firstUnescapedColon(text) {
    for (let i = 0; i < text.length; i++) {
        if (text[i] === "\\") { i++; continue }
        if (text[i] === ":") return i
    }
    return -1
}

// true si el último carácter de `raw` está precedido por un número par de barras.
function endsUnescaped(raw, character) {
    if (raw.length === 0 || raw[raw.length - 1] !== character) return false
    let slashes = 0
    for (let i = raw.length - 2; i >= 0 && raw[i] === "\\"; i--) slashes++
    return slashes % 2 === 0
}

function unescapeValue(raw) {
    let value = raw
    if (value.length >= 2 && value[0] === "\"" && endsUnescaped(value, "\""))
        value = value.slice(1, -1)

    let result = ""
    for (let i = 0; i < value.length; i++) {
        if (value[i] === "\\" && i + 1 < value.length) {
            result += value[++i]
            continue
        }
        result += value[i]
    }
    return result
}

function parseWifiQr(text) {
    if (typeof text !== "string") return null
    const trimmed = text.trim()
    if (!/^WIFI:/i.test(trimmed)) return null

    const fields = {}
    for (const part of splitUnescaped(trimmed.slice(5), ";")) {
        const colon = firstUnescapedColon(part)
        if (colon <= 0) continue
        const key = part.slice(0, colon).trim().toUpperCase()
        if (fields[key] === undefined) fields[key] = part.slice(colon + 1)
    }

    for (const key of ENTERPRISE_FIELDS)
        if (fields[key] !== undefined) return null

    const ssid = fields.S !== undefined ? unescapeValue(fields.S) : ""
    if (ssid.length === 0) return null

    const rawType = fields.T !== undefined ? unescapeValue(fields.T).trim() : ""
    let password = fields.P !== undefined ? unescapeValue(fields.P) : ""

    let security
    if (rawType.toLowerCase() === "nopass") security = "nopass"
    else if (rawType !== "") security = rawType.toUpperCase()
    else security = password.length > 0 ? "WPA" : "nopass"

    if (security.indexOf("EAP") !== -1) return null
    if (security === "nopass") password = ""

    const hidden = fields.H !== undefined && unescapeValue(fields.H).trim().toLowerCase() === "true"

    return { ssid: ssid, password: password, security: security, hidden: hidden }
}
