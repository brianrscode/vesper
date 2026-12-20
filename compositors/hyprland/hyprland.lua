-- Configuración base de Hyprland instalada por Vesper (install.sh).
-- https://wiki.hypr.land/Configuring/Start/
--
-- Estos archivos los reemplaza el instalador en cada instalación (no en las
-- actualizaciones de la shell). Lo personal —monitores, distribución de teclado,
-- tus programas, atajos propios— va en modules/user.lua, que se carga al final
-- (así sus valores ganan) y que el instalador nunca toca.

require("modules.monitors")
require("modules.autostart")
require("modules.env_variables")
require("modules.permissions")
require("modules.look_and_feel")
require("modules.workspace_rules")
require("modules.misc")
require("modules.input")
require("modules.keybindings")
require("modules.windows_and_workspaces")

-- Ajustes personales. Si modules/user.lua no existe se ignora; si existe y tiene
-- un error, el error se muestra igual que en cualquier otro módulo.
local ok, err = pcall(require, "modules.user")
if not ok and not tostring(err):find("module 'modules.user' not found", 1, true) then
	error(err, 0)
end
