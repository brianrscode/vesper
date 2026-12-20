------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/Configuring/Basics/Monitors/

-- Regla genérica: cualquier salida con su resolución preferida, posición
-- automática y escala 1. Define tus monitores (resolución, posición, escala)
-- en modules/user.lua, por ejemplo:
--
-- hl.monitor({ output = "HDMI-A-1", mode = "2560x1080@60", position = "0x0", scale = 1 })

hl.monitor({
	output = "",
	mode = "preferred",
	position = "auto",
	scale = 1,
})
