#!/usr/bin/env python3
"""Pruebas de tui.py: dibujo puro (render) y selección que recibe install.sh."""
import importlib.util
import unittest
from pathlib import Path


PATH = Path(__file__).resolve().parents[1] / "tui.py"
spec = importlib.util.spec_from_file_location("vesper_tui", PATH)
tui = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tui)

LOGO_ROW = tui.logo_lines()[0]


def state(local=True, **values):
    s = tui.State(local)
    s.values.update(values)
    return s


def text(s, width=80, height=24, unicode=True):
    return "\n".join(tui.render(s, width, height, unicode))


def press(s, *keys):
    outcome = None
    for key in keys:
        outcome = tui.handle_key(s, key)
    return outcome


class RenderTests(unittest.TestCase):
    def assert_fits(self, lines, width, height):
        self.assertEqual(len(lines), height)
        for line in lines:
            self.assertLessEqual(len(line), width)

    def test_80x24_form(self):
        lines = tui.render(state(), 80, 24)
        self.assert_fits(lines, 80, 24)
        screen = "\n".join(lines)
        self.assertIn("╭─ Vesper · Instalador ─", screen)
        self.assertIn("╰", screen)
        self.assertIn("❯ Acción", screen)
        self.assertIn("‹ Instalar ›", screen)
        self.assertIn("[x] Sí", screen)
        self.assertIn("[ Instalar ]", screen)
        self.assertNotIn(LOGO_ROW, screen)
        self.assertIn("↑↓ mover · ←→ cambiar · Espacio marcar · Enter continuar · Esc salir", lines[-1])

    def test_60x20_form_shortens_footer(self):
        lines = tui.render(state(), 60, 20)
        self.assert_fits(lines, 60, 20)
        screen = "\n".join(lines)
        self.assertIn("Tema SDDM", screen)
        self.assertIn("[ Instalar ]", screen)
        self.assertNotIn(LOGO_ROW, screen)
        self.assertIn("Enter continuar", lines[-1])
        self.assertNotIn("Espacio marcar", lines[-1])

    def test_100x40_shows_logo(self):
        lines = tui.render(state(), 100, 40)
        self.assert_fits(lines, 100, 40)
        self.assertIn(LOGO_ROW, "\n".join(lines))
        self.assertNotIn(LOGO_ROW, text(state(), 100, 29))

    def test_logo_size(self):
        logo = tui.logo_lines()
        self.assertLessEqual(len(logo), 6)
        self.assertTrue(all(len(line) <= 50 for line in logo))

    def test_below_minimum(self):
        for width, height in ((49, 24), (80, 17), (20, 5)):
            lines = tui.render(state(), width, height)
            self.assert_fits(lines, width, height)
            self.assertNotIn("Acción", "\n".join(lines))
        self.assertIn("Agranda la terminal (mín. 50x18)", text(state(), 40, 12))
        self.assertIn("Tamaño actual: 40x12", text(state(), 40, 12))

    def test_minimum_fits_every_screen(self):
        for screen in ("form", "summary"):
            for action in ("install", "update", "sddm"):
                s = state(action=action, source="version", version="v0.9.0", install_sddm="yes")
                s.screen = screen
                lines = tui.render(s, 50, 18)
                self.assert_fits(lines, 50, 18)
                screen_text = "\n".join(lines)
                self.assertIn("╰", screen_text)
                if screen == "summary":
                    self.assertIn("[ Confirmar ]", screen_text)

    def test_ascii_fallback(self):
        screen = text(state(), 80, 24, unicode=False)
        self.assertIn("+- Vesper - Instalador -", screen)
        self.assertIn("> Acción", screen)
        self.assertIn("< Instalar >", screen)
        self.assertTrue(all(ord(c) < 128 or c in "óáéíúñÚ¿" for c in screen), screen)

    def test_hidden_fields_per_action(self):
        install = text(state(action="install"))
        for label in ("Origen", "Dependencias", "Configuración base", "Compositor", "Keybindings", "Tema SDDM"):
            self.assertIn(label, install)
        for action in ("update", "sddm"):
            screen = text(state(action=action))
            self.assertIn("Origen", screen)
            for label in ("Dependencias", "Configuración base", "Compositor", "Keybindings", "Tema SDDM"):
                self.assertNotIn(label, screen)
        self.assertIn("Versión ", text(state(source="version")))
        self.assertNotIn("Versión ", text(state()))
        no_config = text(state(install_config="no"))
        self.assertNotIn("Compositor", no_config)
        self.assertNotIn("Keybindings", no_config)
        self.assertNotIn("Keybindings", text(state(compositor="none")))

    def test_local_option_only_when_available(self):
        s = state(local=False)
        s.focus = "source"
        seen = set()
        for _ in range(5):
            press(s, "right")
            seen.add(s.values["source"])
        self.assertEqual(seen, {"release", "version"})
        s = state(local=True)
        s.focus = "source"
        press(s, "left")
        self.assertEqual(s.values["source"], "local")

    def test_button_text_per_action(self):
        self.assertIn("[ Instalar ]", text(state(action="install")))
        self.assertIn("[ Actualizar ]", text(state(action="update")))
        self.assertIn("[ Aplicar tema ]", text(state(action="sddm")))

    def test_description_of_focused_field(self):
        s = state()
        self.assertIn("Instala dependencias", text(s))
        press(s, "down")
        self.assertIn("último release", text(s))


class NavigationTests(unittest.TestCase):
    def test_navigation_skips_hidden_fields(self):
        s = state(action="update")
        press(s, "down")
        self.assertEqual(s.focus, "source")
        press(s, "down")
        self.assertEqual(s.focus, "apply")
        press(s, "down")
        self.assertEqual(s.focus, "action")
        press(s, "up")
        self.assertEqual(s.focus, "apply")

    def test_space_and_arrows_toggle_checkbox(self):
        s = state()
        s.focus = "install_deps"
        press(s, "space")
        self.assertEqual(s.values["install_deps"], "no")
        press(s, "left")
        self.assertEqual(s.values["install_deps"], "yes")

    def test_sddm_defaults_to_detect(self):
        self.assertEqual(tui.initial_values()["install_sddm"], "detect")
        s = state()
        s.focus = "install_sddm"
        press(s, "right")
        self.assertEqual(s.values["install_sddm"], "yes")
        press(s, "right")
        self.assertEqual(s.values["install_sddm"], "no")

    def test_esc_asks_before_leaving(self):
        s = state()
        self.assertIsNone(press(s, "esc"))
        self.assertIn("¿Salir sin instalar? (s/N)", text(s))
        self.assertIsNone(press(s, "n"))
        self.assertEqual(s.screen, "form")
        self.assertEqual(press(s, "esc", "s"), "cancel")

    def test_enter_shows_summary_then_confirm(self):
        s = state()
        press(s, "enter")
        self.assertEqual(s.screen, "summary")
        self.assertIsNone(press(s, "right", "enter"))   # Volver
        self.assertEqual(s.screen, "form")
        press(s, "enter")
        press(s, "esc")                                  # Esc = Volver
        self.assertEqual(s.screen, "form")
        self.assertEqual(press(s, "enter", "enter"), "confirm")

    def test_version_prompt(self):
        s = state(source="version")
        press(s, "enter")   # falta la versión: se abre el editor con el error
        self.assertEqual(s.screen, "edit")
        self.assertEqual(s.focus, "version")
        frame = tui.layout(s, 80, 24)
        self.assertIsNotNone(frame.cursor)
        self.assertIn("Indica la versión", text(s))
        press(s, "x", "!", "enter")
        self.assertEqual(s.screen, "edit")
        self.assertIn("Versión no válida: x!", text(s))
        press(s, "esc")     # Esc vuelve al formulario sin cambiar nada
        self.assertEqual((s.screen, s.values["version"]), ("form", ""))
        self.assertIsNone(tui.layout(s, 80, 24).cursor)
        press(s, "enter")
        press(s, *"0.9.1", "enter")
        self.assertEqual((s.screen, s.values["version"]), ("form", "v0.9.1"))
        press(s, *["down"] * 6)
        self.assertEqual(s.focus, "apply")
        press(s, "enter")
        self.assertEqual(s.screen, "summary")
        self.assertIn("Versión v0.9.1", text(s))

    def test_normalize_version(self):
        self.assertEqual(tui.normalize_version("v0.9.0"), ("v0.9.0", ""))
        self.assertEqual(tui.normalize_version(" 1.2.3 "), ("v1.2.3", ""))
        self.assertTrue(tui.normalize_version("")[1])
        self.assertTrue(tui.normalize_version("v1 2")[1])
        self.assertTrue(tui.normalize_version("main")[1])


class SummaryTests(unittest.TestCase):
    def summary(self, **values):
        s = state(**values)
        s.screen = "summary"
        return text(s, 80, 24)

    def test_install_summary(self):
        screen = self.summary()
        for expected in ("Resumen", "Instalar Vesper", "Último release", "Se instalan",
                         "Detectar al instalar", "Incluidos", "Preguntar si SDDM está activo",
                         "~/.config/vesper/backups", "Se pedirá sudo para: dependencias.",
                         "[ Confirmar ]", "[ Volver ]"):
            self.assertIn(expected, screen)

    def test_sudo_line(self):
        self.assertIn("Se pedirá sudo para: tema SDDM.", self.summary(install_deps="no", install_sddm="yes"))
        self.assertIn("Se pedirá sudo para: dependencias, tema SDDM.", self.summary(install_sddm="yes"))
        self.assertIn("No se necesita sudo.", self.summary(install_deps="no", install_sddm="no"))
        self.assertIn("Puede pedir sudo", self.summary(install_deps="no"))
        self.assertIn("Se pedirá sudo para: tema SDDM.", self.summary(action="sddm"))
        self.assertIn("No se necesita sudo.", self.summary(action="update"))

    def test_no_backup_line_without_config(self):
        self.assertNotIn("backups", self.summary(compositor="none"))
        self.assertNotIn("backups", self.summary(install_config="no"))
        self.assertNotIn("backups", self.summary(action="update"))


class ResultTests(unittest.TestCase):
    def test_update(self):
        self.assertEqual(tui.build_result(state(action="update", install_sddm="yes").values),
                         {"action": "update", "source": "release"})
        self.assertEqual(
            tui.build_result(state(action="update", source="version", version="v0.9.0").values),
            {"action": "update", "source": "version", "version": "v0.9.0"})

    def test_sddm_only(self):
        self.assertEqual(tui.build_result(state(action="sddm", install_deps="no").values),
                         {"action": "sddm", "source": "release"})
        self.assertEqual(tui.build_result(state(action="sddm", source="local").values),
                         {"action": "sddm", "source": "local"})

    def test_install_defaults(self):
        self.assertEqual(tui.build_result(state().values), {
            "action": "install", "source": "release", "install_deps": "yes",
            "install_config": "yes", "compositor": "auto",
            "install_keybindings": "yes", "install_sddm": "detect",
        })

    def test_install_with_no_compositor(self):
        result = tui.build_result(state(compositor="none", install_deps="no", install_sddm="no").values)
        self.assertEqual(result, {
            "action": "install", "source": "release", "install_deps": "no",
            "install_config": "no", "compositor": "none", "install_sddm": "no",
        })

    def test_install_choices(self):
        result = tui.build_result(state(compositor="niri", install_keybindings="no",
                                        install_sddm="yes", source="local").values)
        self.assertEqual(result["compositor"], "niri")
        self.assertEqual(result["install_keybindings"], "no")
        self.assertEqual(result["install_sddm"], "yes")
        self.assertEqual(result["source"], "local")
        self.assertNotIn("version", result)


if __name__ == "__main__":
    unittest.main()
