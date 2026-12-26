.pragma library

// Lógica pura de la animación de desbloqueo (sin QML): PRNG con semilla, parámetros de
// cada murciélago, curva de la cortina (wipe) y posición de cada murciélago en el tiempo.
//
// Unidades (todas normalizadas, así la misma semilla sirve en cualquier monitor):
//   t        tiempo de la animación, de 0 a 1
//   x, w     fracción del ancho de la pantalla (x = centro)
//   y, h     fracción del alto de la pantalla  (y = centro; 0 arriba, 1 abajo)
//   size     ancho del murciélago como fracción del ALTO de la pantalla
//   aspect   ancho / alto de la pantalla

// Alto / ancho del viewBox de los SVG (100×60).
var BAT_RATIO = 0.6
// 40–220 px en una pantalla de 1080 px de alto.
var MIN_SIZE = 40 / 1080
var MAX_SIZE = 220 / 1080

// El borde de la cortina sigue una curva que empieza EDGE_MARGIN por debajo de la pantalla
// y termina EDGE_MARGIN por encima; así la franja de murciélagos que lo tapa entra y sale
// de la pantalla junto con él. La cortina visible va de ~0.53 s a ~1.47 s (de 2 s).
var EDGE_MARGIN = 0.25
var EDGE_START = 0.08
var EDGE_END = 0.92

// Franja que tapa el borde: murciélagos con las alas abiertas (pose 0) sin rotar, colocados
// para que el borde pase por la parte maciza de las alas. En bat_spread.svg, dentro del
// 80 % central del ancho (±SOLID_HALF_WIDTH), el ala es maciza entre el 30 % y el 43 % del
// alto; el borde se coloca en el centro de esa franja.
var SOLID_TOP = 0.30
var SOLID_BOTTOM = 0.43
var SOLID_HALF_WIDTH = 0.4
var EDGE_MIN_SIZE = 0.15
var EDGE_MAX_SIZE = 0.2
var EDGE_SWAY = 0.008     // en unidades de alto
var EDGE_JITTER = 0.1     // fracción del espacio entre columnas
// La nube que rodea el borde: desfase inicial y velocidad relativa al borde (en alto).
var FRINGE_OFFSET = 0.1
var FRINGE_REL = 0.06

function clamp01(value) {
    return value < 0 ? 0 : (value > 1 ? 1 : value)
}

// mulberry32: rápido, de 32 bits y reproducible con la misma semilla.
function createRng(seed) {
    var state = seed >>> 0
    return function () {
        state = (state + 0x6D2B79F5) >>> 0
        var r = Math.imul(state ^ (state >>> 15), 1 | state)
        r = (r + Math.imul(r ^ (r >>> 7), 61 | r)) ^ r
        return ((r ^ (r >>> 14)) >>> 0) / 4294967296
    }
}

function range(rng, min, max) {
    return min + (max - min) * rng()
}

// Mitad lineal, mitad senoidal: ease in-out suave que nunca se detiene del todo, así los
// murciélagos pegados al borde no se quedan quietos al entrar o salir.
function easeEdge(u) {
    return 0.5 * u + 0.25 * (1 - Math.cos(Math.PI * u))
}

// Posición vertical (normalizada) del borde entre A (arriba) y B (abajo).
function edgePosition(t) {
    var u = clamp01((t - EDGE_START) / (EDGE_END - EDGE_START))
    return 1 + EDGE_MARGIN - (1 + 2 * EDGE_MARGIN) * easeEdge(u)
}

// 0 = todo es A; 1 = todo es B. El recorte de A mide (1 - wipe) del alto.
function wipeProgress(t) {
    return clamp01(1 - edgePosition(t))
}

// Columnas de la franja del borde para que, con jitter y balanceo, se solapen siempre.
function edgeColumns(aspect) {
    var usable = 2 * SOLID_HALF_WIDTH * EDGE_MIN_SIZE - 2 * EDGE_SWAY
    return Math.max(2, Math.ceil((1 + 2 * EDGE_JITTER) * aspect / usable * 1.05))
}

function pickPose(rng) {
    var r = rng()
    return r < 0.4 ? 0 : (r < 0.75 ? 1 : 2)
}

// Parámetros comunes; cada rol ajusta los suyos después.
function baseBat(rng, role) {
    return {
        role: role,
        x0: 0.5,
        size: MIN_SIZE,
        pose: 0,
        rotation: range(rng, -12, 12),
        flapMs: range(rng, 170, 230),
        flapPhase: range(rng, 0, 230),
        swayAmp: range(rng, 0.01, 0.03),
        swayFreq: range(rng, 1, 2.5),
        swayPhase: range(rng, 0, 2 * Math.PI),
        drift: range(rng, -0.06, 0.06),
        start: 0,
        travel: 1,
        offset: 0,
        rel: 0,
        glide: false,
        bobAmp: 0,
        bobPhase: range(rng, 0, 2 * Math.PI)
    }
}

// Murciélagos que cruzan la pantalla de abajo hacia arriba en [start, start + travel].
function flyer(rng, role, startMin, startMax, travelMin, travelMax, sizeMin, sizeMax) {
    var bat = baseBat(rng, role)
    bat.x0 = range(rng, 0.04, 0.96)
    bat.size = range(rng, sizeMin, sizeMax)
    bat.pose = pickPose(rng)
    bat.start = range(rng, startMin, startMax)
    bat.travel = range(rng, travelMin, travelMax)
    return bat
}

// Genera `count` murciélagos. La franja del borde ("edge") tiene prioridad: siempre lleva
// las columnas necesarias para el aspecto dado; el resto se reparte entre los demás roles.
//   lead    pocos al principio, sobre A
//   cloud   la nube densa del centro
//   edge    columnas pegadas al borde de la cortina (lo esconden)
//   fringe  la nube alrededor del borde; adelantan o se rezagan respecto a él
//   trail   los rezagados del final, sobre B
function generateBats(seed, count, aspect) {
    var rng = createRng(seed)
    var bats = []
    var columns = Math.min(count, edgeColumns(aspect))
    var rest = Math.max(0, count - columns)
    var fringe = Math.round(rest * 0.5)
    var lead = Math.round(rest * 0.16)
    var trail = Math.round(rest * 0.13)
    var cloud = Math.max(0, rest - fringe - lead - trail)
    var i
    var bat

    for (i = 0; i < columns; i++) {
        bat = baseBat(rng, "edge")
        bat.x0 = (i + 0.5 + range(rng, -EDGE_JITTER, EDGE_JITTER)) / columns
        bat.size = range(rng, EDGE_MIN_SIZE, EDGE_MAX_SIZE)
        // Planean con las alas abiertas, sin aletear ni rotar: así la parte maciza
        // del ala queda siempre sobre el borde. La nube de alrededor pone el movimiento.
        bat.pose = 0
        bat.glide = true
        bat.rotation = 0
        bat.swayAmp = EDGE_SWAY
        bat.offset = (0.5 - (SOLID_TOP + SOLID_BOTTOM) / 2) * bat.size * BAT_RATIO
        bats.push(bat)
    }
    for (i = 0; i < fringe; i++) {
        bat = baseBat(rng, "fringe")
        bat.x0 = range(rng, 0.02, 0.98)
        bat.size = range(rng, 0.08, MAX_SIZE)
        bat.pose = pickPose(rng)
        // Suma de dos uniformes: más murciélagos cerca del borde que lejos de él.
        bat.offset = (range(rng, -1, 1) + range(rng, -1, 1)) / 2 * FRINGE_OFFSET
        bat.rel = range(rng, -FRINGE_REL, FRINGE_REL)
        bat.bobAmp = 0.01
        bats.push(bat)
    }
    for (i = 0; i < lead; i++)
        bats.push(flyer(rng, "lead", 0, 0.2, 0.3, 0.45, MIN_SIZE, MAX_SIZE))
    for (i = 0; i < cloud; i++)
        bats.push(flyer(rng, "cloud", 0.2, 0.5, 0.22, 0.34, 0.06, MAX_SIZE))
    for (i = 0; i < trail; i++)
        bats.push(flyer(rng, "trail", 0.62, 0.76, 0.2, 0.22, MIN_SIZE, MAX_SIZE))
    return bats
}

// Pose en el instante `ms`: las poses 0 y 1 se alternan cada medio ciclo (aleteo);
// la pose envuelta (2) se queda igual y aletea encogiéndose (ver squashAt).
function poseAt(bat, ms) {
    if (bat.pose === 2 || bat.glide) return bat.pose
    var half = Math.floor((ms + bat.flapPhase) / (bat.flapMs / 2))
    return (half + bat.pose) % 2
}

// Escala vertical: entre 0.85 y 1 solo para la pose envuelta.
function squashAt(bat, ms) {
    if (bat.pose !== 2 || bat.glide) return 1
    return 0.925 + 0.075 * Math.cos(2 * Math.PI * (ms + bat.flapPhase) / bat.flapMs)
}

// Estado de un murciélago en el tiempo t (0..1) de una animación de `durationMs`.
function batState(bat, t, aspect, durationMs) {
    var ms = t * durationMs
    var squash = squashAt(bat, ms)
    var w = bat.size / aspect
    var h = bat.size * BAT_RATIO * squash
    var sway = bat.swayAmp * Math.sin(2 * Math.PI * bat.swayFreq * t + bat.swayPhase) / aspect
    var x
    var y
    var active

    if (bat.role === "edge" || bat.role === "fringe") {
        x = bat.x0 + sway
        y = edgePosition(t) + bat.offset + bat.rel * (t - 0.5)
            + bat.bobAmp * Math.sin(2 * Math.PI * 3 * t + bat.bobPhase)
        active = true
    } else {
        var u = (t - bat.start) / bat.travel
        active = u >= 0 && u <= 1
        var from = 1 + h / 2 + 0.01
        var to = -h / 2 - 0.01
        x = bat.x0 + sway + bat.drift * clamp01(u) / aspect
        y = from + (to - from) * clamp01(u)
    }

    var onScreen = y + h / 2 > 0 && y - h / 2 < 1 && x + w / 2 > 0 && x - w / 2 < 1
    return {
        x: x,
        y: y,
        w: w,
        h: h,
        rotation: bat.rotation,
        pose: poseAt(bat, ms),
        visible: active && onScreen
    }
}

function visibleCount(bats, t, aspect) {
    var count = 0
    for (var i = 0; i < bats.length; i++)
        if (batState(bats[i], t, aspect, 2000).visible) count++
    return count
}
