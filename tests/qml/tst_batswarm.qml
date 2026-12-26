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
        for (const role of ["lead", "cloud", "edge", "fringe", "trail"])
            verify(roles[role], "falta el rol " + role)
    }

    function test_density_low_high_low() {
        const bats = Logic.generateBats(1337, 80, 16 / 9)
        const counts = sample(100, t => Logic.visibleCount(bats, t, 16 / 9))
        const early = Math.max.apply(null, counts.slice(0, 21))   // 0–0.4 s
        const mid = Math.min.apply(null, counts.slice(35, 66))    // 0.7–1.3 s
        const late = Math.max.apply(null, counts.slice(80))       // 1.6–2.0 s
        verify(early >= 1 && early <= 15, "inicio: " + early)
        verify(mid >= 35, "fase densa: " + mid)
        verify(late >= 1 && late <= 15, "final: " + late)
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

    function test_edge_band_hides_wipe_edge() {
        for (const aspect of aspects) {
            const bats = Logic.generateBats(2024, 80, aspect).filter(bat => bat.role === "edge")
            let checked = 0
            for (let step = 0; step <= 200; step++) {
                const t = step / 200
                const wipe = Logic.wipeProgress(t)
                if (wipe <= 0 || wipe >= 1) continue
                checked++
                const edgeY = 1 - wipe
                const states = bats.map(bat => Logic.batState(bat, t, aspect, 2000))
                for (let i = 0; i <= 240; i++) {
                    const x = i / 240
                    // Debe pasar por la parte maciza del ala (no solo por el rectángulo).
                    const covered = states.some(s => s.visible && s.rotation === 0 && s.pose === 0
                        && Math.abs(s.x - x) <= Logic.SOLID_HALF_WIDTH * s.w
                        && edgeY >= s.y - s.h / 2 + Logic.SOLID_TOP * s.h
                        && edgeY <= s.y - s.h / 2 + Logic.SOLID_BOTTOM * s.h)
                    verify(covered, "borde visible en x=" + x + " t=" + t + " aspecto " + aspect)
                }
            }
            verify(checked > 50, "pocos pasos con la cortina en movimiento: " + checked)
        }
    }

    function test_wing_flap() {
        const bats = Logic.generateBats(5, 80, 16 / 9)
        const flapper = bats.find(bat => bat.pose !== 2 && !bat.glide)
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
