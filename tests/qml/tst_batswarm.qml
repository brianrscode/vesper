import QtTest
import "../../src/quickshell/lockscreen/BatSwarmLogic.js" as Logic

TestCase {
    name: "BatSwarmLogic"

    readonly property var aspects: [9 / 16, 4 / 3, 16 / 9, 21 / 9, 32 / 9]

    // Recorre t = 0..1 en `steps` pasos y devuelve los valores de `fn(t)`.
    function sample(steps, fn) {
        const out = []
        for (let i = 0; i <= steps; i++) out.push(fn(i / steps))
        return out
    }

    function test_rng_is_deterministic() {
        const a = Logic.createRng(1234)
        const b = Logic.createRng(1234)
        const c = Logic.createRng(4321)
        let differs = false
        for (let i = 0; i < 200; i++) {
            const va = a()
            compare(va, b())
            verify(va >= 0 && va < 1, "valor fuera de [0, 1): " + va)
            if (va !== c()) differs = true
        }
        verify(differs, "semillas distintas deberían dar secuencias distintas")
    }

    function test_generation_is_deterministic() {
        const first = Logic.generateBats(42, 80, 16 / 9)
        compare(first.length, 80)
        compare(JSON.stringify(Logic.generateBats(42, 80, 16 / 9)), JSON.stringify(first))
        verify(JSON.stringify(Logic.generateBats(43, 80, 16 / 9)) !== JSON.stringify(first))
    }

    function test_bat_parameters_in_range() {
        const roles = {}
        for (const bat of Logic.generateBats(7, 80, 16 / 9)) {
            roles[bat.role] = true
            verify(bat.size >= Logic.MIN_SIZE && bat.size <= Logic.MAX_SIZE, "tamaño " + bat.size)
            verify(bat.pose === 0 || bat.pose === 1 || bat.pose === 2, "pose " + bat.pose)
            verify(Math.abs(bat.rotation) <= 12, "rotación " + bat.rotation)
            verify(bat.flapMs >= 160 && bat.flapMs <= 240, "aleteo " + bat.flapMs)
        }
        for (const role of ["lead", "cloud", "swarm", "trail"])
            verify(roles[role], "falta el rol " + role)
    }

    // Tamaños muy distintos en todos los roles: algunos enormes, ninguna fila de iguales.
    function test_size_variety() {
        for (const seed of [7, 42, 1337]) {
            const bats = Logic.generateBats(seed, 70, 16 / 9)
            const sizes = bats.map(bat => bat.size)
            const min = Math.min.apply(null, sizes)
            const max = Math.max.apply(null, sizes)
            verify(max / min >= 5, "max/min = " + max / min)
            // Alto del murciélago respecto al alto de la pantalla.
            verify(bats.some(bat => bat.size * Logic.BAT_RATIO >= 0.2), "ningún murciélago grande")
            verify(max * Logic.BAT_RATIO <= 0.3 + 1e-9 && min * Logic.BAT_RATIO >= 0.04 - 1e-9)
            const distinct = {}
            for (const size of sizes) distinct[size.toFixed(4)] = true
            verify(Object.keys(distinct).length > sizes.length * 0.9, "tamaños repetidos")
            // Sesgada: la mayoría medianos, pocos enormes.
            const heights = bats.map(bat => bat.size * Logic.BAT_RATIO)
            const large = heights.filter(h => h >= Logic.LARGE_HEIGHT[0]).length
            const small = heights.filter(h => h < Logic.MEDIUM_HEIGHT[0]).length
            verify(large >= 1 && large <= bats.length * 0.35, "grandes: " + large)
            verify(small >= 1, "ningún murciélago pequeño")
            verify(bats.length - large - small > bats.length / 2, "la mayoría deben ser medianos")
            for (const role of ["lead", "cloud", "swarm", "trail"]) {
                const roleSizes = bats.filter(bat => bat.role === role).map(bat => bat.size)
                verify(Math.max.apply(null, roleSizes) > Math.min.apply(null, roleSizes) * 1.5,
                       "rol " + role + " con tamaños casi iguales")
            }
        }
    }

    function test_density_low_high_low() {
        const bats = Logic.generateBats(1337, 80, 16 / 9)
        const counts = sample(100, t => Logic.visibleCount(bats, t, 16 / 9))
        const early = Math.max.apply(null, counts.slice(0, 21))   // 0–0.4 s
        const mid = Math.min.apply(null, counts.slice(35, 66))    // 0.7–1.3 s
        const late = Math.max.apply(null, counts.slice(80))       // 1.6–2.0 s
        // La nube del borde ya asoma al final de esas ventanas: "pocos" = hasta 1/4.
        verify(early >= 1 && early <= 20, "inicio: " + early)
        verify(mid >= 35, "fase densa: " + mid)
        verify(late >= 1 && late <= 20, "final: " + late)
        verify(mid > early * 2 && mid > late * 2, "la curva debe ser baja → alta → baja")
    }

    function test_wipe_is_monotonic() {
        const values = sample(1000, Logic.wipeProgress)
        compare(values[0], 0)
        compare(values[1000], 1)
        for (let i = 1; i < values.length; i++)
            verify(values[i] >= values[i - 1], "no monótono en t=" + i / 1000)
        fuzzyCompare(Logic.wipeProgress(0.5), 0.5, 0.001)
        // Empieza cerca de 0.5 s y termina cerca de 1.5 s (de 2 s).
        compare(Logic.wipeProgress(0.22), 0)
        verify(Logic.wipeProgress(0.3) > 0)
        verify(Logic.wipeProgress(0.7) < 1)
        compare(Logic.wipeProgress(0.78), 1)
        // Ease in-out: más lento en los extremos que en el centro.
        const startSpeed = Logic.wipeProgress(0.3) - Logic.wipeProgress(0.28)
        const midSpeed = Logic.wipeProgress(0.51) - Logic.wipeProgress(0.49)
        verify(midSpeed > startSpeed, "debe acelerar hacia el centro")
    }

    function test_all_bats_offscreen_at_start_and_end() {
        for (const aspect of aspects) {
            const bats = Logic.generateBats(99, 80, aspect)
            compare(Logic.visibleCount(bats, 0, aspect), 0, "t=0, aspecto " + aspect)
            compare(Logic.visibleCount(bats, 1, aspect), 0, "t=1, aspecto " + aspect)
        }
    }

    // En la fase densa hay muchos más murciélagos por unidad de alto cerca del borde
    // (±15 % del alto) que en el resto de la pantalla.
    function test_swarm_denser_around_edge() {
        for (const aspect of aspects) {
            for (const seed of [2024, 1337]) {
                const bats = Logic.generateBats(seed, 70, aspect)
                let near = 0
                let far = 0
                let checked = 0
                for (let step = 0; step <= 200; step++) {
                    const t = step / 200
                    const edgeY = 1 - Logic.wipeProgress(t)
                    if (edgeY < 0.2 || edgeY > 0.8) continue
                    checked++
                    for (const bat of bats) {
                        const s = Logic.batState(bat, t, aspect, 2000)
                        if (!s.visible) continue
                        if (Math.abs(s.y - edgeY) <= 0.15) near++
                        else far++
                    }
                }
                verify(checked > 20, "pocos pasos en la fase densa: " + checked)
                verify(far > 0, "también debe haber murciélagos lejos del borde")
                // La franja del borde mide 0.3 del alto; el resto, 0.7.
                const ratio = (near / 0.3) / (far / 0.7)
                verify(ratio >= 3, "densidad borde/resto = " + ratio + " (aspecto " + aspect + ")")
            }
        }
    }

    // Sin filas: las posiciones horizontales de la nube del borde no forman columnas regulares.
    function test_no_regular_row() {
        const xs = Logic.generateBats(2024, 70, 16 / 9).filter(bat => bat.role === "swarm")
            .map(bat => bat.x0).sort((a, b) => a - b)
        const gaps = []
        for (let i = 1; i < xs.length; i++) gaps.push(xs[i] - xs[i - 1])
        const mean = gaps.reduce((a, b) => a + b, 0) / gaps.length
        const sd = Math.sqrt(gaps.reduce((a, b) => a + (b - mean) * (b - mean), 0) / gaps.length)
        verify(sd / mean > 0.5, "espaciado demasiado regular: " + sd / mean)
    }

    function test_wing_flap() {
        const bats = Logic.generateBats(5, 80, 16 / 9)
        const flapper = bats.find(bat => bat.pose !== 2)
        const wrapped = bats.find(bat => bat.pose === 2)
        // Alterna entre alas abiertas (0) y en V (1) cada medio ciclo (80–120 ms).
        const seen = {}
        for (let ms = 0; ms < 400; ms += 10) seen[Logic.poseAt(flapper, ms)] = true
        verify(seen[0] && seen[1] && !seen[2], "el aleteo debe alternar 0 ↔ 1")
        const half = flapper.flapMs / 2
        verify(half >= 80 && half <= 120, "medio ciclo " + half)
        // El murciélago envuelto no cambia de pose: se encoge en vertical.
        const squash = sample(40, t => Logic.squashAt(wrapped, t * 400))
        verify(Math.min.apply(null, squash) < 0.95 && Math.max.apply(null, squash) <= 1)
        for (let ms = 0; ms < 400; ms += 10) compare(Logic.poseAt(wrapped, ms), 2)
    }
}
