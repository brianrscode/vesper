import QtTest
import "../../src/quickshell/clipboard/ClipboardLogic.js" as Logic

TestCase {
    name: "ClipboardLogic"

    function textPin(id, text) {
        return { id: id, type: "text", text: text, mime: "text/plain", pinnedAt: 1 }
    }

    function imagePin(id, hash, preview) {
        return { id: id, type: "image", file: "/tmp/pins/" + id + ".png", mime: "image/png",
                 pinnedAt: 1, hash: hash, preview: preview }
    }

    function historyText(id, preview) {
        return { id: id, raw: id + "\t" + preview, preview: preview, isImage: false, extension: "" }
    }

    function historyImage(id, preview) {
        return { id: id, raw: id + "\t" + preview, preview: preview, isImage: true, extension: "png" }
    }

    // --- pins.json ---

    function test_parse_valid_pins() {
        const text = JSON.stringify([
            textPin("a", "hola"),
            imagePin("b", "abc", "[[ binary data 1 KiB png 2x2 ]]")
        ])
        const result = Logic.parsePins(text)
        compare(result.corrupt, false)
        compare(result.pins.length, 2)
        compare(result.pins[0].text, "hola")
        compare(result.pins[1].file, "/tmp/pins/b.png")
        compare(result.pins[1].hash, "abc")
    }

    function test_parse_missing_or_empty_is_not_corrupt() {
        for (const input of ["", "   ", null, undefined]) {
            const result = Logic.parsePins(input)
            compare(result.pins.length, 0)
            compare(result.corrupt, false)
        }
    }

    function test_parse_corrupt_json() {
        for (const input of ["{not json", "{\"a\": 1}", "42", "\"texto\""]) {
            const result = Logic.parsePins(input)
            compare(result.pins.length, 0, "input " + input)
            compare(result.corrupt, true, "input " + input)
        }
    }

    // Entradas inválidas se descartan sin perder las válidas.
    function test_parse_drops_invalid_entries() {
        const text = JSON.stringify([
            textPin("a", "ok"),
            { id: "b", type: "text" },
            { id: "c", type: "image" },
            { type: "text", text: "sin id" },
            { id: "d", type: "video", text: "x" },
            "cadena",
            null,
            textPin("a", "id duplicado")
        ])
        const result = Logic.parsePins(text)
        compare(result.corrupt, false)
        compare(result.pins.length, 1)
        compare(result.pins[0].id, "a")
        compare(result.pins[0].text, "ok")
    }

    function test_serialize_roundtrip() {
        const pins = [textPin("a", "línea 1\nlínea \"2\""), imagePin("b", "h", "p")]
        const text = Logic.serializePins(pins)
        verify(text.endsWith("\n"))
        const back = Logic.parsePins(text)
        compare(back.corrupt, false)
        compare(back.pins.length, 2)
        compare(back.pins[0].text, "línea 1\nlínea \"2\"")
        compare(back.pins[1].hash, "h")
    }

    // --- togglePin ---

    function test_toggle_adds_at_front() {
        const result = Logic.togglePin([textPin("a", "uno")], textPin("b", "dos"), 10)
        compare(result.changed, true)
        compare(result.full, false)
        compare(result.pins.map(p => p.id), ["b", "a"])
    }

    function test_toggle_removes_existing_id() {
        const pins = [textPin("a", "uno"), textPin("b", "dos")]
        const result = Logic.togglePin(pins, { id: "a" }, 10)
        compare(result.changed, true)
        compare(result.full, false)
        compare(result.pins.map(p => p.id), ["b"])
        // No muta la lista original.
        compare(pins.length, 2)
    }

    function test_toggle_refuses_when_full() {
        const pins = []
        for (let i = 0; i < 10; i++) pins.push(textPin("p" + i, "t" + i))
        const result = Logic.togglePin(pins, textPin("nuevo", "once"), 10)
        compare(result.changed, false)
        compare(result.full, true)
        compare(result.pins.length, 10)
        verify(result.pins.every(p => p.id !== "nuevo"))
    }

    function test_toggle_unpin_works_when_full() {
        const pins = []
        for (let i = 0; i < 10; i++) pins.push(textPin("p" + i, "t" + i))
        const result = Logic.togglePin(pins, { id: "p3" }, 10)
        compare(result.changed, true)
        compare(result.full, false)
        compare(result.pins.length, 9)
    }

    function test_toggle_duplicate_content_is_noop() {
        const pins = [textPin("a", "igual"), imagePin("b", "hash1", "p")]
        let result = Logic.togglePin(pins, textPin("c", "igual"), 10)
        compare(result.changed, false)
        compare(result.full, false)
        compare(result.pins.length, 2)
        result = Logic.togglePin(pins, imagePin("d", "hash1", "p"), 10)
        compare(result.changed, false)
        compare(result.pins.length, 2)
    }

    function test_can_pin() {
        compare(Logic.canPin([], 10), true)
        const pins = []
        for (let i = 0; i < 10; i++) pins.push(textPin("p" + i, "t" + i))
        compare(Logic.canPin(pins, 10), false)
    }

    // --- vista previa estilo cliphist ---

    function test_preview_like_cliphist() {
        compare(Logic.cliphistPreview("  hola \n\t mundo  "), "hola mundo")
        const long = "x".repeat(150)
        compare(Logic.cliphistPreview(long), "x".repeat(100) + "…")
        compare(Logic.cliphistPreview("x".repeat(100)), "x".repeat(100))
        // Cuenta caracteres (runas), no unidades UTF-16.
        compare(Logic.cliphistPreview("😀".repeat(101)), "😀".repeat(100) + "…")
    }

    // --- dedupe ---

    function test_dedupe_hides_pinned_text() {
        const items = [historyText("1", "hola mundo"), historyText("2", "otro")]
        const pins = [textPin("a", "hola\n  mundo")]
        const visible = Logic.dedupeHistory(items, pins, {})
        compare(visible.map(i => i.id), ["2"])
    }

    function test_dedupe_hides_pinned_image_by_hash() {
        const items = [historyImage("1", "[[ binary data 1 KiB png 2x2 ]]"),
                       historyImage("2", "[[ binary data 1 KiB png 2x2 ]]"),
                       historyText("3", "texto")]
        const pins = [imagePin("a", "h1", "[[ binary data 1 KiB png 2x2 ]]")]
        const visible = Logic.dedupeHistory(items, pins, { "1": "h1", "2": "h2" })
        compare(visible.map(i => i.id), ["2", "3"])
    }

    // Sin hash conocido, la imagen se muestra (no se oculta por coincidir solo la vista previa).
    function test_dedupe_image_without_hash_is_kept() {
        const items = [historyImage("1", "[[ binary data 1 KiB png 2x2 ]]")]
        const pins = [imagePin("a", "h1", "[[ binary data 1 KiB png 2x2 ]]")]
        compare(Logic.dedupeHistory(items, pins, {}).length, 1)
    }

    function test_dedupe_no_pins() {
        const items = [historyText("1", "a"), historyImage("2", "b")]
        compare(Logic.dedupeHistory(items, [], {}).length, 2)
        compare(Logic.dedupeHistory(items, null, null).length, 2)
    }

    function test_hash_candidates_only_matching_previews() {
        const items = [historyImage("1", "[[ binary data 1 KiB png 2x2 ]]"),
                       historyImage("2", "[[ binary data 9 KiB png 8x8 ]]"),
                       historyText("3", "[[ binary data 1 KiB png 2x2 ]]")]
        const pins = [imagePin("a", "h1", "[[ binary data 1 KiB png 2x2 ]]")]
        compare(Logic.imageHashCandidates(items, pins).map(i => i.id), ["1"])
        compare(Logic.imageHashCandidates(items, []).length, 0)
    }

    // --- configuración de cliphist ---

    function test_set_max_items_empty_config() {
        compare(Logic.setMaxItems("", 100), "max-items 100\n")
        compare(Logic.setMaxItems(null, 100), "max-items 100\n")
    }

    function test_set_max_items_replaces_line_and_keeps_others() {
        const config = "# mi config\nmax-dedupe-search 50\nmax-items 750\npreview-width 80\n"
        compare(Logic.setMaxItems(config, 250),
                "# mi config\nmax-dedupe-search 50\nmax-items 250\npreview-width 80\n")
    }

    function test_set_max_items_appends_when_missing() {
        compare(Logic.setMaxItems("# comentario\npreview-width 80\n", 50),
                "# comentario\npreview-width 80\nmax-items 50\n")
    }

    function test_set_max_items_missing_trailing_newline() {
        // Reemplazo: se respeta que no haya salto final.
        compare(Logic.setMaxItems("preview-width 80\nmax-items 750", 100),
                "preview-width 80\nmax-items 100")
        // Añadido: no se pega a la última línea.
        compare(Logic.setMaxItems("preview-width 80", 100),
                "preview-width 80\nmax-items 100\n")
    }

    function test_set_max_items_ignores_comments_and_similar_keys() {
        const config = "# max-items 10\nmax-items-extra 3\n  max-items   20  \n"
        compare(Logic.setMaxItems(config, 500),
                "# max-items 10\nmax-items-extra 3\nmax-items 500\n")
    }

    function test_set_max_items_unchanged_returns_same_text() {
        const config = "# x\nmax-items 100\n"
        compare(Logic.setMaxItems(config, 100), config)
    }

    // --- limpiar ---

    // "Clear" solo vacía el historial de cliphist: nada toca el directorio de fijados.
    function test_clear_commands_do_not_touch_pins() {
        const commands = Logic.clearCommands()
        compare(commands, [["cliphist", "wipe"], ["wl-copy", "--clear"]])
    }
}
