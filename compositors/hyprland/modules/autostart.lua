-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

-- Vesper y el historial del portapapeles (cliphist).
-- Agrega tus propios programas en modules/user.lua con otro hl.on("hyprland.start", ...).

hl.on("hyprland.start", function()
	hl.exec_cmd("wl-paste --type text --watch cliphist store")
	hl.exec_cmd("wl-paste --type image --watch cliphist store")
	hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/vesper")
end)
