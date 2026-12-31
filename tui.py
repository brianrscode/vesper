#!/usr/bin/env python3
"""Interfaz de terminal (curses) para install.sh.

Solo elige opciones: escribe la selección en JSON (--result) y termina con
código 0; si el usuario cancela, termina con código 2. No instala nada.

La parte de dibujo es pura (layout/render) para poder probarla sin terminal.
"""

import argparse
import curses
import json
import locale
import os
import re
import textwrap


VERSION_RE = re.compile(r"v[0-9A-Za-z._-]+")
VERSION_MAX = 32

MIN_WIDTH = 50
MIN_HEIGHT = 18
MAX_BOX_WIDTH = 72
LOGO_MIN_HEIGHT = 30
LABEL_WIDTH = 20
TITLE = "Vesper · Instalador"

# Campos del formulario: (clave, etiqueta, tipo, opciones).
#   choice: lista de (valor, texto)   check: "yes"/"no"   text: versión
FIELDS = (
    ("action", "Acción", "choice", (
        ("install", "Instalar"),
        ("update", "Actualizar"),
        ("sddm", "Solo tema SDDM"),
    )),
    ("source", "Origen", "choice", (
        ("release", "Último release"),
        ("version", "Versión específica"),
        ("local", "Repositorio local"),
    )),
    ("version", "Versión", "text", ()),
    ("install_deps", "Dependencias", "check", ()),
    ("install_config", "Configuración base", "check", ()),
    ("compositor", "Compositor", "choice", (
        ("auto", "Detectar"),
        ("hyprland", "Hyprland"),
        ("niri", "niri"),
        ("all", "Hyprland y niri"),
        ("none", "Ninguno"),
    )),
    ("install_keybindings", "Keybindings", "check", ()),
    ("install_sddm", "Tema SDDM", "choice", (
        ("detect", "Detectar"),
        ("yes", "Sí"),
        ("no", "No"),
    )),
)
FIELD = {key: (label, kind, options) for key, label, kind, options in FIELDS}
BUTTON = "apply"

BUTTON_TEXT = {"install": "Instalar", "update": "Actualizar", "sddm": "Aplicar tema"}

DESCRIPTIONS = {
    ("action", "install"): "Instala dependencias, la shell y la configuración que marques.",
    ("action", "update"): "Actualiza solo la shell; no toca paquetes ni tu configuración.",
    ("action", "sddm"): "Instala o reaplica solo el tema de SDDM (usa sudo).",
    ("source", "release"): "Descarga el último release publicado en GitHub.",
    ("source", "version"): "Descarga un tag concreto de GitHub (p. ej. v0.9.0).",
    ("source", "local"): "Usa la copia del repositorio donde está install.sh.",
    ("version", None): "Pulsa Enter para escribir el tag que quieres instalar.",
    ("install_deps", None): "Paquetes del sistema con pacman/AUR o dnf (usa sudo).",
    ("install_config", None): "Configuración base del compositor; antes se respalda la tuya.",
    ("compositor", "auto"): "Detecta Hyprland y niri; si hay ambos, pregunta al instalar.",
    ("compositor", "hyprland"): "Configura solo Hyprland (hypr/hyprland.lua).",
    ("compositor", "niri"): "Configura solo niri (niri/config.kdl).",
    ("compositor", "all"): "Configura Hyprland y niri.",
    ("compositor", "none"): "No toca la configuración de ningún compositor.",
    ("install_keybindings", None): "Incluye los atajos de teclado de Vesper.",
    ("install_sddm", "detect"): "Si SDDM es tu gestor de sesión activo, se pregunta al instalar.",
    ("install_sddm", "yes"): "Instala el tema de SDDM de Vesper (usa sudo).",
    ("install_sddm", "no"): "No instala el tema de SDDM.",
    (BUTTON, None): "Muestra un resumen antes de aplicar nada.",
}

LOGO_LETTERS = {
    "V": ("█   █", "█   █", "█   █", " █ █ ", "  █  "),
    "E": ("█████", "█    ", "████ ", "█    ", "█████"),
    "S": (" ████", "█    ", " ███ ", "    █", "████ "),
    "P": ("████ ", "█   █", "████ ", "█    ", "█    "),
    "R": ("████ ", "█   █", "████ ", "█  █ ", "█   █"),
}
LOGO_TAGLINE = "shell para Hyprland y niri"


def logo_lines(unicode=True):
    rows = [" ".join(LOGO_LETTERS[c][i] for c in "VESPER") for i in range(5)]
    return rows if unicode else [row.replace("█", "#") for row in rows]


GLYPHS = {
    True: {
        "tl": "╭", "tr": "╮", "bl": "╰", "br": "╯", "h": "─", "v": "│",
        "focus": "❯", "left": "‹", "right": "›", "dot": "·",
        "updown": "↑↓", "leftright": "←→",
    },
    False: {
        "tl": "+", "tr": "+", "bl": "+", "br": "+", "h": "-", "v": "|",
        "focus": ">", "left": "<", "right": ">", "dot": "-",
        "updown": "Arriba/Abajo", "leftright": "Izq/Der",
    },
}


# ---------------------------------------------------------------------------
# Estado y lógica (sin curses)
# ---------------------------------------------------------------------------

def initial_values():
    return {
        "action": "install",
        "source": "release",
        "version": "",
        "install_deps": "yes",
        "install_config": "yes",
        "compositor": "auto",
        "install_keybindings": "yes",
        "install_sddm": "detect",
    }


class State:
    def __init__(self, local_available=False, backup_dir="~/.config/vesper/backups"):
        self.values = initial_values()
        self.local_available = local_available
        self.backup_dir = backup_dir
        self.focus = "action"
        self.screen = "form"          # form | edit | summary | confirm_exit
        self.summary_choice = 0       # 0 Confirmar, 1 Volver
        self.notice = ""
        self.notice_style = "warning"
        self.buffer = ""


def options_for(key, local_available):
    options = FIELD[key][2]
    if key == "source" and not local_available:
        options = tuple(o for o in options if o[0] != "local")
    return options


def visible_fields(values):
    """Campos que aplican a la acción elegida, en orden."""
    action = values["action"]
    shown = ["action", "source"]
    if values["source"] == "version":
        shown.append("version")
    if action == "install":
        shown += ["install_deps", "install_config"]
        if values["install_config"] == "yes":
            shown.append("compositor")
            if values["compositor"] != "none":
                shown.append("install_keybindings")
        shown.append("install_sddm")
    return shown


def focusable(values):
    return visible_fields(values) + [BUTTON]


def normalize_version(text):
    """Devuelve (versión, error). Igual que install.sh: '0.9.0' -> 'v0.9.0'."""
    value = text.strip()
    if not value:
        return "", "Indica una versión (p. ej. v0.9.0)."
    if value[0].isdigit():
        value = "v" + value
    if not VERSION_RE.fullmatch(value):
        return "", f"Versión no válida: {value} (usa algo como v0.9.0)."
    return value, ""


def build_result(values):
    """Selección para install.sh; solo incluye lo que aplica a la acción."""
    action = values["action"]
    result = {"action": action, "source": values["source"]}
    if values["source"] == "version":
        result["version"] = values["version"]
    if action != "install":
        return result
    config = values["install_config"] == "yes" and values["compositor"] != "none"
    result["install_deps"] = values["install_deps"]
    result["install_config"] = "yes" if config else "no"
    result["compositor"] = values["compositor"] if config else "none"
    if config:
        result["install_keybindings"] = values["install_keybindings"]
    result["install_sddm"] = values["install_sddm"]
    return result


def _move(state, step):
    order = focusable(state.values)
    index = order.index(state.focus) if state.focus in order else 0
    state.focus = order[(index + step) % len(order)]


def _cycle(state, key, step):
    label, kind, _ = FIELD[key]
    if kind == "check":
        state.values[key] = "no" if state.values[key] == "yes" else "yes"
        return
    options = [o[0] for o in options_for(key, state.local_available)]
    current = state.values[key]
    index = options.index(current) if current in options else 0
    state.values[key] = options[(index + step) % len(options)]


def _start_edit(state, message=""):
    state.screen = "edit"
    state.buffer = state.values["version"]
    state.notice = message
    state.notice_style = "danger"


def _continue(state):
    if state.values["source"] == "version":
        version, error = normalize_version(state.values["version"])
        if error:
            state.focus = "version"
            _start_edit(state, "Indica la versión a instalar (p. ej. v0.9.0).")
            return
        state.values["version"] = version
    state.screen = "summary"
    state.summary_choice = 0
    state.notice = ""


def handle_key(state, key):
    """Aplica una tecla (nombre normalizado). Devuelve 'confirm', 'cancel' o None."""
    if key == "resize":
        return None

    if state.screen == "confirm_exit":
        if key in ("s", "S", "y", "Y"):
            return "cancel"
        state.screen = "form"
        state.notice = ""
        return None

    if state.screen == "edit":
        if key == "esc":
            state.screen = "form"
            state.notice = ""
        elif key == "enter":
            version, error = normalize_version(state.buffer)
            if error:
                state.notice, state.notice_style = error, "danger"
            else:
                state.values["version"] = version
                state.screen = "form"
                state.notice = ""
        elif key == "backspace":
            state.buffer = state.buffer[:-1]
        elif key == "space":
            pass
        elif len(key) == 1 and key.isprintable() and len(state.buffer) < VERSION_MAX:
            state.buffer += key
        return None

    if state.screen == "summary":
        if key in ("left", "right", "tab", "btab", "h", "l"):
            state.summary_choice = 1 - state.summary_choice
        elif key in ("esc", "q"):
            state.screen = "form"
        elif key in ("enter", "space"):
            if state.summary_choice == 0:
                return "confirm"
            state.screen = "form"
        return None

    # Formulario.
    if state.focus not in focusable(state.values):
        state.focus = "action"
    focus = state.focus
    if key in ("esc", "q", "Q"):
        state.screen = "confirm_exit"
        state.notice, state.notice_style = "¿Salir sin instalar? (s/N)", "warning"
        return None
    state.notice = ""
    if key in ("up", "btab", "k"):
        _move(state, -1)
    elif key in ("down", "tab", "j"):
        _move(state, 1)
    elif focus == BUTTON:
        if key in ("enter", "space"):
            _continue(state)
    elif focus == "version":
        if key in ("enter", "space", "right"):
            _start_edit(state)
    elif key in ("left", "right", "space", "h", "l"):
        _cycle(state, focus, -1 if key in ("left", "h") else 1)
    elif key == "enter":
        _continue(state)
    return None


# ---------------------------------------------------------------------------
# Dibujo puro: lista de elementos (y, x, texto, estilo) y su versión en texto
# ---------------------------------------------------------------------------

def _option_text(key, value):
    for option, text in FIELD[key][2]:
        if option == value:
            return text
    return value


def description(state):
    focus = state.focus
    if focus in ("action", "source", "compositor", "install_sddm"):
        return DESCRIPTIONS.get((focus, state.values[focus]), "")
    return DESCRIPTIONS.get((focus, None), "")


def footer_text(state, unicode=True, width=80):
    g = GLYPHS[unicode]
    d = f" {g['dot']} "
    if state.screen == "edit":
        variants = [d.join(["Escribe la versión", "Enter aceptar", "Esc cancelar"]),
                    d.join(["Enter aceptar", "Esc cancelar"])]
    elif state.screen == "summary":
        variants = [d.join([f"{g['leftright']} elegir", "Enter aceptar", "Esc volver"]),
                    d.join(["Enter aceptar", "Esc volver"])]
    elif state.screen == "confirm_exit":
        variants = [d.join(["s salir", "cualquier otra tecla vuelve"]), "s salir"]
    else:
        variants = [
            d.join([f"{g['updown']} mover", f"{g['leftright']} cambiar", "Espacio marcar",
                    "Enter continuar", "Esc salir"]),
            d.join([f"{g['updown']} mover", f"{g['leftright']} cambiar", "Enter continuar", "Esc salir"]),
            d.join([f"{g['updown']} mover", "Enter continuar", "Esc salir"]),
            d.join(["Enter continuar", "Esc salir"]),
        ]
    for text in variants:
        if len(text) <= width:
            return text
    return variants[-1][:width]


def _wrap(text, width):
    return textwrap.wrap(text, width) or [""]


def summary_rows(state):
    """Filas del resumen: lista de (etiqueta, valor, estilo) y notas (texto, estilo)."""
    v = state.values
    action = v["action"]
    if v["source"] == "version":
        source = f"Versión {v['version']}"
    else:
        source = _option_text("source", v["source"])
    rows = []
    notes = []
    if action == "update":
        rows.append(("Acción", "Actualizar solo la shell", "text"))
        rows.append(("Origen", source, "text"))
        notes.append(("No se tocan dependencias, configuración ni SDDM.", "desc"))
        notes.append(("No se necesita sudo.", "success"))
        return rows, notes
    if action == "sddm":
        rows.append(("Acción", "Instalar solo el tema SDDM", "text"))
        rows.append(("Origen", source, "text"))
        notes.append(("La shell y tu configuración no cambian.", "desc"))
        notes.append(("Se pedirá sudo para: tema SDDM.", "warning"))
        return rows, notes

    result = build_result(v)
    deps = result["install_deps"] == "yes"
    config = result["install_config"] == "yes"
    sddm = result["install_sddm"]
    rows.append(("Acción", "Instalar Vesper", "text"))
    rows.append(("Origen", source, "text"))
    rows.append(("Dependencias", "Se instalan" if deps else "No se instalan",
                 "success" if deps else "desc"))
    if config:
        compositor = {
            "auto": "Detectar al instalar",
            "hyprland": "Hyprland",
            "niri": "niri",
            "all": "Hyprland y niri",
        }[result["compositor"]]
        rows.append(("Compositor", compositor, "success"))
        keys = result["install_keybindings"] == "yes"
        rows.append(("Keybindings", "Incluidos" if keys else "No incluidos",
                     "success" if keys else "desc"))
    else:
        rows.append(("Compositor", "No se toca su configuración", "desc"))
    rows.append(("Tema SDDM", {
        "detect": "Preguntar si SDDM está activo",
        "yes": "Se instala",
        "no": "No se instala",
    }[sddm], "success" if sddm == "yes" else "desc"))

    if config:
        notes.append((f"Tu configuración se respalda en {state.backup_dir} antes de reemplazarla.",
                      "desc"))
    need = [name for name, on in (("dependencias", deps), ("tema SDDM", sddm == "yes")) if on]
    if need:
        notes.append((f"Se pedirá sudo para: {', '.join(need)}.", "warning"))
    elif sddm == "detect":
        notes.append(("Puede pedir sudo si aceptas el tema de SDDM.", "desc"))
    else:
        notes.append(("No se necesita sudo.", "success"))
    return rows, notes


class Frame:
    def __init__(self):
        self.items = []      # (y, x, texto, estilo)
        self.cursor = None   # (y, x) mientras se escribe la versión

    def add(self, y, x, text, style="text"):
        if text:
            self.items.append((y, x, text, style))


def _too_small(frame, width, height, unicode):
    lines = [
        (f"Agranda la terminal (mín. {MIN_WIDTH}x{MIN_HEIGHT})", "warning"),
        (f"Tamaño actual: {width}x{height}", "desc"),
        ("Esc para salir", "desc"),
    ]
    top = max(0, (height - len(lines)) // 2)
    for i, (text, style) in enumerate(lines):
        if top + i < height:
            text = text[:width]
            frame.add(top + i, max(0, (width - len(text)) // 2), text, style)
    return frame


def _form_body(state, inner, height, unicode):
    """Filas del formulario: cada fila es lista de (x, texto, estilo)."""
    g = GLYPHS[unicode]
    body = [[]]
    cursor_row = None
    if height >= LOGO_MIN_HEIGHT:
        logo = logo_lines(unicode)
        if len(logo[0]) <= inner:
            pad = (inner - len(logo[0])) // 2
            for line in logo:
                body.append([(pad, line, "logo")])
            tag = LOGO_TAGLINE
            body.append([((inner - len(tag)) // 2, tag, "accent")])
            body.append([])

    for key in visible_fields(state.values):
        label, kind, _ = FIELD[key]
        focused = state.focus == key and state.screen in ("form", "edit", "confirm_exit")
        row = [(0, g["focus"] if focused else " ", "focus"),
               (2, label, "focus" if focused else "label")]
        value = state.values[key]
        x = 2 + LABEL_WIDTH
        if kind == "check":
            on = value == "yes"
            row.append((x, "[x] Sí" if on else "[ ] No",
                        "focus" if focused else ("success" if on else "desc")))
        elif kind == "text":
            if state.screen == "edit" and key == "version":
                row.append((x, state.buffer, "text"))
                cursor_row = (len(body), x + len(state.buffer))
            elif value:
                row.append((x, value, "focus" if focused else "text"))
            else:
                row.append((x, "(Enter para escribir)", "desc"))
        else:
            text = f"{g['left']} {_option_text(key, value)} {g['right']}"
            row.append((x, text, "focus" if focused else "text"))
        body.append(row)

    body.append([])
    button = f"[ {BUTTON_TEXT[state.values['action']]} ]"
    focused = state.focus == BUTTON
    body.append([((inner - len(button)) // 2, button, "button_focus" if focused else "button")])
    body.append([])
    desc = _wrap(description(state), inner)[:2]
    for i in range(2):
        body.append([(0, desc[i], "desc")] if i < len(desc) else [])
    notice = state.notice[:inner]
    body.append([(0, notice, state.notice_style)] if notice else [])
    return body, cursor_row


def _summary_body(state, inner, height, unicode):
    body = [[], [(0, "Resumen", "title")], []]
    rows, notes = summary_rows(state)
    label_w = 16
    for label, value, style in rows:
        body.append([(2, label, "label"), (2 + label_w, value[: inner - 2 - label_w], style)])
    note_lines = [[]]
    for text, style in notes:
        for line in _wrap(text, inner - 2):
            note_lines.append([(2, line, style)])
    body += note_lines
    buttons = [("[ Confirmar ]", 0), ("[ Volver ]", 1)]
    total = sum(len(b) for b, _ in buttons) + 4
    x = max(0, (inner - total) // 2)
    row = []
    for text, index in buttons:
        row.append((x, text, "button_focus" if state.summary_choice == index else "button"))
        x += len(text) + 4
    body.append([])
    body.append(row)
    body.append([])
    # Si no cabe, se quitan filas vacías (nunca los botones).
    limit = height - 3
    if len(body) > limit:
        body.pop()
    while len(body) > limit and [] in body[:-1]:
        body.remove([])
    return body, None


def layout(state, width, height, unicode=True):
    frame = Frame()
    if width < MIN_WIDTH or height < MIN_HEIGHT:
        return _too_small(frame, width, height, unicode)
    g = GLYPHS[unicode]
    box_w = min(width - 2 if width - 2 >= MIN_WIDTH else width, MAX_BOX_WIDTH)
    inner = box_w - 4
    if state.screen == "summary":
        body, cursor_row = _summary_body(state, inner, height, unicode)
    else:
        body, cursor_row = _form_body(state, inner, height, unicode)
    body = body[: height - 3]
    box_h = len(body) + 2
    top = max(0, (height - 1 - box_h) // 2)
    left = (width - box_w) // 2

    title = f" {TITLE if unicode else TITLE.replace('·', '-')} "
    frame.add(top, left, g["tl"] + g["h"], "border")
    frame.add(top, left + 2, title, "title")
    rest = box_w - 3 - len(title)
    frame.add(top, left + 2 + len(title), g["h"] * rest + g["tr"], "border")
    for i, row in enumerate(body):
        y = top + 1 + i
        frame.add(y, left, g["v"], "border")
        frame.add(y, left + box_w - 1, g["v"], "border")
        for x, text, style in row:
            frame.add(y, left + 2 + x, text[: max(0, inner - x)], style)
    frame.add(top + box_h - 1, left, g["bl"] + g["h"] * (box_w - 2) + g["br"], "border")
    if cursor_row is not None:
        frame.cursor = (top + 1 + cursor_row[0], left + 2 + min(cursor_row[1], inner - 1))

    footer = footer_text(state, unicode, width)
    frame.add(height - 1, max(0, (width - len(footer)) // 2), footer, "desc")
    return frame


def render(state, width, height, unicode=True):
    """Pantalla en texto plano (sin colores): lista de `height` líneas."""
    grid = [[" "] * width for _ in range(height)]
    for y, x, text, _ in layout(state, width, height, unicode).items:
        if not 0 <= y < height:
            continue
        for i, char in enumerate(text):
            if 0 <= x + i < width:
                grid[y][x + i] = char
    return ["".join(row).rstrip() for row in grid]


# ---------------------------------------------------------------------------
# curses
# ---------------------------------------------------------------------------

STYLE_COLORS = {
    # estilo: (color 256, color básico, atributos)
    "title": (111, curses.COLOR_BLUE, curses.A_BOLD),
    "text": (255, -1, 0),
    "label": (146, -1, 0),
    "desc": (146, -1, curses.A_DIM),
    "border": (237, curses.COLOR_BLUE, curses.A_DIM),
    "focus": (111, curses.COLOR_BLUE, curses.A_BOLD),
    "success": (73, curses.COLOR_GREEN, 0),
    "danger": (204, curses.COLOR_RED, curses.A_BOLD),
    "warning": (179, curses.COLOR_YELLOW, 0),
    "logo": (111, curses.COLOR_BLUE, curses.A_BOLD),
    "accent": (125, curses.COLOR_MAGENTA, 0),
    "button": (111, curses.COLOR_BLUE, curses.A_BOLD),
    "button_focus": (111, curses.COLOR_BLUE, curses.A_BOLD | curses.A_REVERSE),
}
PLAIN_ATTRS = {
    "title": curses.A_BOLD, "focus": curses.A_BOLD, "logo": curses.A_BOLD,
    "danger": curses.A_BOLD, "warning": curses.A_BOLD, "desc": curses.A_DIM,
    "button": curses.A_BOLD, "button_focus": curses.A_BOLD | curses.A_REVERSE,
}


def init_styles():
    if os.environ.get("NO_COLOR") or not curses.has_colors():
        return {name: PLAIN_ATTRS.get(name, 0) for name in STYLE_COLORS}
    curses.start_color()
    try:
        curses.use_default_colors()
        background = -1
    except curses.error:
        background = curses.COLOR_BLACK
    rich = curses.COLORS >= 256
    styles = {}
    for pair, (name, (c256, basic, attrs)) in enumerate(STYLE_COLORS.items(), start=1):
        color = c256 if rich else basic
        if color == -1 and background != -1:
            color = curses.COLOR_WHITE
        try:
            curses.init_pair(pair, color, background)
            styles[name] = curses.color_pair(pair) | attrs
        except curses.error:
            styles[name] = PLAIN_ATTRS.get(name, 0)
    if not rich:
        styles["label"] = curses.color_pair(list(STYLE_COLORS).index("label") + 1)
    return styles


KEY_NAMES = {
    curses.KEY_UP: "up", curses.KEY_DOWN: "down", curses.KEY_LEFT: "left",
    curses.KEY_RIGHT: "right", curses.KEY_ENTER: "enter", curses.KEY_BACKSPACE: "backspace",
    curses.KEY_BTAB: "btab", curses.KEY_RESIZE: "resize",
    "\n": "enter", "\r": "enter", "\x1b": "esc", " ": "space", "\t": "tab",
    "\x7f": "backspace", "\b": "backspace",
}


def key_name(key):
    if key in KEY_NAMES:
        return KEY_NAMES[key]
    if isinstance(key, str):
        return key
    return ""


def _set_cursor(visible):
    try:
        curses.curs_set(1 if visible else 0)
    except curses.error:
        pass


def paint(stdscr, frame, styles):
    stdscr.erase()
    height, width = stdscr.getmaxyx()
    for y, x, text, style in frame.items:
        if not (0 <= y < height and 0 <= x < width):
            continue
        try:
            stdscr.addstr(y, x, text[: width - x], styles.get(style, 0))
        except curses.error:
            pass  # la última celda de la pantalla siempre da error
    if frame.cursor:
        _set_cursor(True)
        try:
            stdscr.move(*frame.cursor)
        except curses.error:
            pass
    else:
        _set_cursor(False)
    stdscr.refresh()


def run(stdscr, local_available, unicode, backup_dir):
    styles = init_styles()
    stdscr.keypad(True)
    state = State(local_available, backup_dir)
    while True:
        height, width = stdscr.getmaxyx()
        paint(stdscr, layout(state, width, height, unicode), styles)
        try:
            key = key_name(stdscr.get_wch())
        except curses.error:
            continue
        if width < MIN_WIDTH or height < MIN_HEIGHT:
            if key in ("esc", "q", "Q"):
                return None
            continue
        outcome = handle_key(state, key)
        if outcome == "confirm":
            _set_cursor(False)
            return build_result(state.values)
        if outcome == "cancel":
            return None


def backup_hint():
    config = os.environ.get("XDG_CONFIG_HOME")
    home = os.path.expanduser("~")
    if config and os.path.abspath(config) != os.path.join(home, ".config"):
        return os.path.join(config, "vesper", "backups")
    return "~/.config/vesper/backups"


def main(argv=None):
    parser = argparse.ArgumentParser(description="TUI del instalador de Vesper.")
    parser.add_argument("--result", required=True, help="archivo JSON con la selección")
    parser.add_argument("--local-available", action="store_true")
    args = parser.parse_args(argv)
    os.environ.setdefault("ESCDELAY", "25")
    try:
        locale.setlocale(locale.LC_ALL, "")
    except locale.Error:
        pass
    encoding = (locale.getpreferredencoding(False) or "").lower().replace("-", "")
    unicode = encoding in ("utf8", "utf_8")
    try:
        result = curses.wrapper(run, args.local_available, unicode, backup_hint())
    except KeyboardInterrupt:
        result = None
    if result is None:
        return 2
    with open(args.result, "w", encoding="utf-8") as stream:
        json.dump(result, stream)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
