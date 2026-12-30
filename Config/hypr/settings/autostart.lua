local variables = require("variables")

local function shQuote(s)
	return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

local home = os.getenv("HOME") or "/home/sparsha"
local launcher = home .. "/.config/hypr/scripts/autostart.sh"
local cursor_theme = shQuote(variables.cursorTheme or "Bibata-Modern-Ice")
local cursor_size = tostring(variables.cursorSize or 20)

hl.on("hyprland.start", function()
	-- Let Hyprland settle after login, then run Bluetooth/utils, wallpaper,
	-- Matugen colors + cursor, and Quickshell in order.
	local startup = "sleep 1.5 && CURSOR_THEME=" .. cursor_theme
		.. " CURSOR_SIZE=" .. cursor_size
		.. " . " .. shQuote(launcher)
	hl.exec_cmd("setsid -f sh -c " .. shQuote(startup))
end)
