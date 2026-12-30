import QtTest
import "../../src/quickshell/core/FullscreenLogic.js" as Logic

TestCase {
    name: "FullscreenLogic"

    function toplevel(fullscreen, activated, screenNames) {
        return {
            fullscreen: fullscreen,
            activated: activated,
            screens: screenNames.map(name => ({ name: name }))
        }
    }

    function test_fullscreen_activated_on_screen() {
        compare(Logic.isFullscreen([toplevel(true, true, ["DP-1"])], "DP-1"), true)
        // Entre varias ventanas basta con una que cumpla.
        compare(Logic.isFullscreen([
            toplevel(false, true, ["DP-1"]),
            toplevel(true, true, ["HDMI-A-1", "DP-1"])
        ], "DP-1"), true)
    }

    // niri marca fullscreen también en espacios de trabajo inactivos.
    function test_fullscreen_not_activated() {
        compare(Logic.isFullscreen([toplevel(true, false, ["DP-1"])], "DP-1"), false)
    }

    function test_activated_not_fullscreen() {
        compare(Logic.isFullscreen([toplevel(false, true, ["DP-1"])], "DP-1"), false)
    }

    function test_other_screen() {
        compare(Logic.isFullscreen([toplevel(true, true, ["HDMI-A-1"])], "DP-1"), false)
    }

    function test_no_toplevels() {
        compare(Logic.isFullscreen([], "DP-1"), false)
        compare(Logic.isFullscreen(null, "DP-1"), false)
        compare(Logic.isFullscreen(undefined, "DP-1"), false)
    }

    function test_empty_screens() {
        compare(Logic.isFullscreen([toplevel(true, true, [])], "DP-1"), false)
        compare(Logic.isFullscreen([{ fullscreen: true, activated: true, screens: null }], "DP-1"), false)
    }

    function test_missing_screen_name() {
        compare(Logic.isFullscreen([toplevel(true, true, ["DP-1"])], ""), false)
    }
}
