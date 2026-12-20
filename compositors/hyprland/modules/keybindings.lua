---------------------
---- MY PROGRAMS ----
---------------------

-- Cambia la terminal o agrega tus programas en modules/user.lua.
local terminal = "kitty"
-- Ruta absoluta: ~/.local/bin no siempre está en el PATH de la sesión de Hyprland.
local vesper = os.getenv("HOME") .. "/.local/bin/vesper"

---------------------
---- KEYBINDINGS ----
---------------------

-- Los atajos de Vesper usan IPC: vesper ipc call <target> <función> [args]
-- Para cambiar uno, asigna la tecla en modules/user.lua (se carga después).

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Example binds, see https://wiki.hypr.land/Configuring/Basics/Binds/ for more
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())

-- Vesper: paneles
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd(vesper .. " ipc call launcher toggle"))
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd(vesper .. " ipc call powermenu toggle"))
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd(vesper .. " ipc call notifications toggle"))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(vesper .. " ipc call notifications toggle"))
hl.bind(mainMod .. " + K", hl.dsp.exec_cmd(vesper .. " ipc call mode toggle network"))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(vesper .. " ipc call bluetooth toggle"))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd(vesper .. " ipc call clipboard toggle"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(vesper .. " ipc call lockscreen lock"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd(vesper .. " ipc call wallpaper toggle"))
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd(vesper .. " ipc call settings toggle"))

-- Vesper: capturas
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(vesper .. " ipc call screenshot region"))
hl.bind("Print", hl.dsp.exec_cmd(vesper .. " ipc call screenshot region"))

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
	local key = i % 10 -- 10 maps to key 0
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness (Vesper muestra el OSD)
hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd(vesper .. " ipc call audio volumeUp"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd(vesper .. " ipc call audio volumeDown"),
	{ locked = true, repeating = true }
)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd(vesper .. " ipc call audio toggleMute"), { locked = true })
hl.bind(
	"XF86AudioMicMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86MonBrightnessUp",
	hl.dsp.exec_cmd(vesper .. " ipc call brightness brightnessUp"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86MonBrightnessDown",
	hl.dsp.exec_cmd(vesper .. " ipc call brightness brightnessDown"),
	{ locked = true, repeating = true }
)

-- Multimedia (MPRIS a través de Vesper)
hl.bind("XF86AudioNext", hl.dsp.exec_cmd(vesper .. " ipc call media next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd(vesper .. " ipc call media playPause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd(vesper .. " ipc call media playPause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd(vesper .. " ipc call media previous"), { locked = true })

-- Más acciones de Vesper (cópialas a modules/user.lua con una tecla libre):
-- hl.bind(mainMod .. " + C", hl.dsp.exec_cmd(vesper .. " ipc call center toggle"))
-- hl.bind(mainMod .. " + A", hl.dsp.exec_cmd(vesper .. " ipc call audio toggle"))
-- hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(vesper .. " ipc call notifications toggleDnd"))
-- hl.bind(mainMod .. " + U", hl.dsp.exec_cmd(vesper .. " ipc call nightlight toggle"))
-- hl.bind(mainMod .. " + I", hl.dsp.exec_cmd(vesper .. " ipc call caffeine toggle"))
-- hl.bind(mainMod .. " + O", hl.dsp.exec_cmd(vesper .. " ipc call powerprofiles cycle"))
-- hl.bind(mainMod .. " + SHIFT + B", hl.dsp.exec_cmd(vesper .. " ipc call bluetooth scan"))
-- hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd(vesper .. " ipc call clipboard clear"))
-- hl.bind(mainMod .. " + ESCAPE", hl.dsp.exec_cmd(vesper .. " ipc call mode close"))
