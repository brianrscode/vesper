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

// Tamaños: alto del murciélago entre el 4 % y el 30 % del alto de la pantalla, con una
// distribución sesgada: la mayoría medianos, algunos pequeños y unos pocos enormes (en
// 16:9 uno grande ocupa casi un cuarto del ancho). Se guardan como ancho (`size`).
var SMALL_HEIGHT = [0.04, 0.08]
var MEDIUM_HEIGHT = [0.08, 0.18]
var LARGE_HEIGHT = [0.18, 0.30]
var SMALL_SHARE = 0.18
var LARGE_SHARE = 0.22
var MIN_SIZE = SMALL_HEIGHT[0] / BAT_RATIO
var MAX_SIZE = LARGE_HEIGHT[1] / BAT_RATIO

// El borde de la cortina sigue una curva que empieza EDGE_MARGIN por debajo de la pantalla
// y termina EDGE_MARGIN por encima. La cortina visible va de ~0.45 s a ~1.55 s (de 2 s).
var EDGE_MARGIN = 0.25
var EDGE_START = 0.08
var EDGE_END = 0.92

// Murciélagos de la nube del borde ("swarm"): cada uno coincide con el borde en un instante
// al azar de la fase densa, con un desfase vertical aleatorio, y vuela a una velocidad
// parecida a la del borde, así lo acompaña un rato antes de adelantarse o rezagarse.
var SWARM_T = [0.33, 0.67]
var SWARM_OFFSET = 0.2   // desfase máximo respecto al borde (en alto)
var SWARM_SPEED = [0.7, 1.4]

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

// Mitad lineal, mitad senoidal: ease in-out suave que nunca se detiene del todo.
function easeEdge(u) {
    return 0.5 * u + 0.25 * (1 - Math.cos(Math.PI * u))
}

// Posición vertical (normalizada) del borde entre A (arriba) y B (abajo).
function edgePosition(t) {
    var u = clamp01((t - EDGE_START) / (EDGE_END - EDGE_START))
    return 1 + EDGE_MARGIN - (1 + 2 * EDGE_MARGIN) * easeEdge(u)
}

// Velocidad de subida del borde (altos por unidad de t, positiva hacia arriba).
function edgeSpeed(t) {
    var u = clamp01((t - EDGE_START) / (EDGE_END - EDGE_START))
    return (1 + 2 * EDGE_MARGIN) * (0.5 + 0.25 * Math.PI * Math.sin(Math.PI * u))
        / (EDGE_END - EDGE_START)
}

// 0 = todo es A; 1 = todo es B. El recorte de A mide (1 - wipe) del alto.
function wipeProgress(t) {
    return clamp01(1 - edgePosition(t))
}

// Ancho (en altos de pantalla) con la distribución sesgada descrita arriba.
function pickSize(rng) {
    var r = rng()
    var band = r < SMALL_SHARE ? SMALL_HEIGHT
        : (r < 1 - LARGE_SHARE ? MEDIUM_HEIGHT : LARGE_HEIGHT)
    return range(rng, band[0], band[1]) / BAT_RATIO
}

function pickPose(rng) {
    var r = rng()
    return r < 0.4 ? 0 : (r < 0.75 ? 1 : 2)
}

// Todos los murciélagos cruzan la pantalla de abajo hacia arriba en línea recta durante
// [start, start + travel]; fuera de ese intervalo no se ven.
function baseBat(rng, role) {
    var size = pickSize(rng)
    return {
        role: role,
        x0: range(rng, 0.03, 0.97),
        size: size,
        pose: pickPose(rng),
        rotation: range(rng, -12, 12),
        flapMs: range(rng, 170, 230),
        flapPhase: range(rng, 0, 230),
        swayAmp: range(rng, 0.01, 0.03),
        swayFreq: range(rng, 1, 2.5),
        swayPhase: range(rng, 0, 2 * Math.PI),
        drift: range(rng, -0.06, 0.06),
        start: 0,
        travel: 1
    }
}

function flyer(rng, role, startMin, startMax, travelMin, travelMax) {
    var bat = baseBat(rng, role)
    bat.start = range(rng, startMin, startMax)
    bat.travel = range(rng, travelMin, travelMax)
    return bat
}

// Murciélago de la nube del borde: en el instante `tc` su centro está en
// borde + desfase y sube a una velocidad cercana a la del borde.
function swarmBat(rng) {
    var bat = baseBat(rng, "swarm")
    var h = bat.size * BAT_RATIO
    var tc = range(rng, SWARM_T[0], SWARM_T[1])
    // Suma de tres uniformes: concentrados en el borde, con colas a ambos lados.
    var offset = (rng() + rng() + rng() - 1.5) / 1.5 * SWARM_OFFSET
    var yc = edgePosition(tc) + offset
    var from = 1 + h / 2 + 0.01
    var to = -h / 2 - 0.01
    var speed = edgeSpeed(tc) * range(rng, SWARM_SPEED[0], SWARM_SPEED[1])
    // Más rápido si hace falta para entrar después de t=0.01 y salir antes de t=0.99.
    speed = Math.max(speed, (from - yc) / (tc - 0.01), (yc - to) / (0.99 - tc))
    bat.start = tc - (from - yc) / speed
    bat.travel = (from - to) / speed
    return bat
}

// Genera `count` murciélagos repartidos en cuatro roles:
//   lead    pocos al principio, sobre A
//   cloud   sueltos durante la fase densa, por toda la pantalla
//   swarm   la nube densa e irregular alrededor del borde de la cortina
//   trail   los rezagados del final, sobre B
function generateBats(seed, count, aspect) {
    var rng = createRng(seed)
    var bats = []
    var lead = Math.round(count * 0.08)
    var trail = Math.round(count * 0.08)
    var cloud = Math.round(count * 0.18)
    var swarm = Math.max(0, count - lead - trail - cloud)
    var i

    for (i = 0; i < swarm; i++) bats.push(swarmBat(rng))
    for (i = 0; i < lead; i++) bats.push(flyer(rng, "lead", 0, 0.18, 0.3, 0.45))
    for (i = 0; i < cloud; i++) bats.push(flyer(rng, "cloud", 0.22, 0.5, 0.24, 0.34))
    for (i = 0; i < trail; i++) bats.push(flyer(rng, "trail", 0.62, 0.76, 0.2, 0.22))
    return bats
}

// Pose en el instante `ms`: las poses 0 y 1 se alternan cada medio ciclo (aleteo);
// la pose envuelta (2) se queda igual y aletea encogiéndose (ver squashAt).
function poseAt(bat, ms) {
    if (bat.pose === 2) return 2
    var half = Math.floor((ms + bat.flapPhase) / (bat.flapMs / 2))
    return (half + bat.pose) % 2
}

// Escala vertical: entre 0.85 y 1 solo para la pose envuelta.
function squashAt(bat, ms) {
    if (bat.pose !== 2) return 1
    return 0.925 + 0.075 * Math.cos(2 * Math.PI * (ms + bat.flapPhase) / bat.flapMs)
}

// Estado de un murciélago en el tiempo t (0..1) de una animación de `durationMs`.
function batState(bat, t, aspect, durationMs) {
    var ms = t * durationMs
    var full = bat.size * BAT_RATIO
    var w = bat.size / aspect
    var h = full * squashAt(bat, ms)
    var sway = bat.swayAmp * Math.sin(2 * Math.PI * bat.swayFreq * t + bat.swayPhase) / aspect
    var u = (t - bat.start) / bat.travel
    var active = u >= 0 && u <= 1
    var from = 1 + full / 2 + 0.01
    var to = -full / 2 - 0.01
    var x = bat.x0 + sway + bat.drift * clamp01(u) / aspect
    var y = from + (to - from) * clamp01(u)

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
