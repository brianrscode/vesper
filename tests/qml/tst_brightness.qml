import QtTest
import "../../src/quickshell/brightness/BrightnessLogic.js" as Logic

TestCase {
    name: "BrightnessLogic"

    // Salida real de `ddcutil detect --brief` en un portátil con monitor HDMI.
    readonly property string ddcSample: "Invalid display\n"
        + "   I2C bus:          /dev/i2c-1\n"
        + "   DRM connector:    card1-eDP-1\n"
        + "   drm_connector_id: 128\n"
        + "   Monitor:          AUO::\n"
        + "\n"
        + "Display 1\n"
        + "   I2C bus:          /dev/i2c-2\n"
        + "   DRM connector:    card1-HDMI-A-1\n"
        + "   drm_connector_id: 137\n"
        + "   Monitor:          JHW:CR340AU:\n"
        + "\n"

    function test_parse_ddc_detect_real_sample() {
        const entries = Logic.parseDdcDetect(ddcSample)
        compare(entries.length, 2)
        compare(entries[0], {
            displayNumber: 0, valid: false, bus: 1, connector: "eDP-1",
            mfg: "AUO", model: "", serial: ""
        })
        compare(entries[1], {
            displayNumber: 1, valid: true, bus: 2, connector: "HDMI-A-1",
            mfg: "JHW", model: "CR340AU", serial: ""
        })
    }

    function test_parse_ddc_detect_phantom_and_empty() {
        const text = "Display 2\n   I2C bus: /dev/i2c-5\n   DRM connector: card0-DP-2\n"
            + "   Monitor: DEL:U2720Q:ABC:123\n\nPhantom display\n   I2C bus: /dev/i2c-6\n"
            + "   DRM connector: card0-DP-3\n   Monitor: DEL:U2720Q:ABC:123\n"
        const entries = Logic.parseDdcDetect(text)
        compare(entries.length, 1)
        compare(entries[0].displayNumber, 2)
        compare(entries[0].serial, "ABC:123")
        compare(Logic.parseDdcDetect(""), [])
        compare(Logic.parseDdcDetect(null), [])
        compare(Logic.parseDdcDetect("No displays found.\n"), [])
    }

    function test_parse_brightnessctl_list() {
        const text = "amdgpu_bl1,backlight,26214,40%,65535\n"
            + "input3::capslock,leds,0,0%,1\n"
            + "broken,backlight,x,0%,0\n\n"
        compare(Logic.parseBrightnessctlList(text),
            [{ device: "amdgpu_bl1", current: 26214, max: 65535 }])
        compare(Logic.parseBrightnessctlList(""), [])
    }

    function test_parse_getvcp() {
        compare(Logic.parseGetVcp("VCP 10 C 27 100\n"), { current: 27, max: 100 })
        compare(Logic.parseGetVcp("VCP 10 ERR"), null)
        compare(Logic.parseGetVcp(""), null)
    }

    function test_connector_names() {
        compare(Logic.connectorName("card1-HDMI-A-1"), "HDMI-A-1")
        compare(Logic.connectorName("card0-eDP-1"), "eDP-1")
        compare(Logic.connectorName("DP-2"), "DP-2")
        compare(Logic.isInternalConnector("eDP-1"), true)
        compare(Logic.isInternalConnector("LVDS-1"), true)
        compare(Logic.isInternalConnector("HDMI-A-1"), false)
        compare(Logic.isInternalConnector("DP-1"), false)
    }

    function test_identity_keys() {
        compare(Logic.ddcIdentity({ mfg: "JHW", model: "CR340AU", serial: "", connector: "HDMI-A-1" }),
            "ddc:JHW:CR340AU:@HDMI-A-1")
        compare(Logic.ddcIdentity({ mfg: "DEL", model: "U2720Q", serial: "ABC", connector: "DP-1" }),
            "ddc:DEL:U2720Q:ABC")
        compare(Logic.backlightIdentity("amdgpu_bl1"), "backlight:amdgpu_bl1")
    }

    function test_build_displays_real_machine() {
        const displays = Logic.buildDisplays(
            Logic.parseBrightnessctlList("amdgpu_bl1,backlight,26214,40%,65535\n"),
            Logic.parseDdcDetect(ddcSample),
            ["HDMI-A-1", "eDP-1"])
        compare(displays.length, 2)
        // Sigue el orden de las pantallas de Quickshell.
        compare(displays[0].name, "HDMI-A-1")
        compare(displays[0].kind, "ddc")
        compare(displays[0].bus, 2)
        compare(displays[0].ddcDisplay, 1)
        compare(displays[0].model, "CR340AU")
        compare(displays[0].identity, "ddc:JHW:CR340AU:@HDMI-A-1")
        compare(displays[0].available, true)
        compare(displays[1].name, "eDP-1")
        compare(displays[1].kind, "backlight")
        compare(displays[1].device, "amdgpu_bl1")
        compare(displays[1].identity, "backlight:amdgpu_bl1")
        compare(displays[1].available, true)
    }

    function test_build_displays_without_ddc() {
        // Monitor externo sin DDC/CI y otro que ddcutil ni siquiera ve.
        const ddc = Logic.parseDdcDetect("Invalid display\n   I2C bus: /dev/i2c-4\n"
            + "   DRM connector: card1-DP-1\n   Monitor: SAM:C27:\n")
        const displays = Logic.buildDisplays([], ddc, ["DP-1", "DP-2"])
        compare(displays.length, 2)
        compare(displays[0].name, "DP-1")
        compare(displays[0].kind, "ddc")
        compare(displays[0].available, false)
        compare(displays[1].name, "DP-2")
        compare(displays[1].kind, "none")
        compare(displays[1].available, false)
        // Sin pantallas conocidas (tapa cerrada): la luz de fondo usa el nombre del dispositivo.
        const lid = Logic.buildDisplays([{ device: "intel_backlight", current: 1, max: 2 }], [], [])
        compare(lid[0].name, "intel_backlight")
    }

    function test_pick_target() {
        const displays = [
            { name: "eDP-1", available: true },
            { name: "HDMI-A-1", available: true },
            { name: "DP-1", available: false }
        ]
        compare(Logic.pickTarget(displays, "HDMI-A-1"), "HDMI-A-1")
        // Enfocada sin control de brillo o desconocida: la primera disponible.
        compare(Logic.pickTarget(displays, "DP-1"), "eDP-1")
        compare(Logic.pickTarget(displays, ""), "eDP-1")
        compare(Logic.pickTarget([{ name: "DP-1", available: false }], "DP-1"), "")
        compare(Logic.pickTarget([], "eDP-1"), "")
    }

    function test_commands() {
        const hdmi = { kind: "ddc", bus: 2, ddcDisplay: 1 }
        compare(Logic.writeCommand(hdmi, 0.32, 100),
            ["ddcutil", "--bus", "2", "--noverify", "setvcp", "10", "32"])
        compare(Logic.readCommand(hdmi), ["ddcutil", "--bus", "2", "getvcp", "10", "--brief"])
        compare(Logic.writeCommand({ kind: "ddc", bus: -1, ddcDisplay: 3 }, 0.5, 100),
            ["ddcutil", "--display", "3", "--noverify", "setvcp", "10", "50"])
        const panel = { kind: "backlight", device: "amdgpu_bl1" }
        compare(Logic.writeCommand(panel, 0.4), ["brightnessctl", "-d", "amdgpu_bl1", "set", "40%"])
        compare(Logic.readCommand(panel), ["brightnessctl", "-d", "amdgpu_bl1", "-m"])
        compare(Logic.writeCommand({ kind: "none" }, 0.4), [])
    }

    function test_write_queue_keeps_only_latest() {
        let state = { busy: false, pending: null }
        let step = Logic.requestWrite(state, 0.3)
        compare(step, { busy: true, pending: null, start: 0.3 })
        // Mientras escribe, cada valor nuevo reemplaza al pendiente.
        step = Logic.requestWrite(step, 0.4)
        compare(step, { busy: true, pending: 0.4, start: null })
        step = Logic.requestWrite(step, 0.55)
        compare(step, { busy: true, pending: 0.55, start: null })
        // Al terminar se lanza solo el último.
        step = Logic.finishWrite(step)
        compare(step, { busy: true, pending: null, start: 0.55 })
        step = Logic.finishWrite(step)
        compare(step, { busy: false, pending: null, start: null })
    }

    function test_saved_map_roundtrip() {
        const map = Logic.withSaved(Logic.withSaved({}, "ddc:JHW:CR340AU:@HDMI-A-1", 32),
            "backlight:amdgpu_bl1", 40.4)
        const text = Logic.serializeSavedMap(map)
        compare(text, "{\"backlight:amdgpu_bl1\":40,\"ddc:JHW:CR340AU:@HDMI-A-1\":32}")
        compare(Logic.parseSavedMap(text), { "backlight:amdgpu_bl1": 40, "ddc:JHW:CR340AU:@HDMI-A-1": 32 })
    }

    function test_saved_map_is_robust() {
        compare(Logic.parseSavedMap(""), {})
        compare(Logic.parseSavedMap(undefined), {})
        compare(Logic.parseSavedMap("{roto"), {})
        compare(Logic.parseSavedMap("[1,2]"), {})
        compare(Logic.parseSavedMap("42"), {})
        compare(Logic.parseSavedMap("{\"a\":\"50\",\"b\":250,\"c\":0,\"d\":null,\"e\":33.6}"),
            { b: 100, c: 1, e: 34 })
    }
}
