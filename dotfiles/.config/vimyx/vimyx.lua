-- Hint-mode keys. The desktop config binds the launcher shortcut.
local function send(key)
	return hl.dsp.event("vimyx " .. key)
end

hl.define_submap("vimyx", function()
	for c in ("abcdefghijklmnopqrstuvwxyz"):gmatch(".") do
		hl.bind(c, send(c))
		hl.bind("SHIFT + " .. c, send(c:upper()))
		hl.bind("CTRL + " .. c, send("^" .. c))
	end
	hl.bind("2", send("2"))
	hl.bind("catchall", hl.dsp.no_op(), { ignore_mods = true }) -- a stray Enter must not reach the app
	hl.bind("Escape", hl.dsp.submap("reset"))
	hl.bind("SUPER + Space", hl.dsp.submap("reset"))
end)

-- Release the keyboard if Quickshell never shows the hints or loses its window.
local watchdog = hl.timer(function()
	if hl.get_current_submap() ~= "vimyx" then
		return
	end
	for _, layer in ipairs(hl.get_layers({ namespace = "vimyx" })) do
		if layer.mapped then
			return
		end
	end
	hl.dispatch(hl.dsp.submap("reset"))
end, { timeout = 1000, type = "repeat" })

watchdog:set_enabled(hl.get_current_submap() == "vimyx")
hl.on("keybinds.submap", function(name)
	watchdog:set_enabled(name == "vimyx")
end)

-- no fades: labels still fading out would be in the next screenshot
hl.layer_rule({ match = { namespace = "^vimyx$" }, no_anim = true })
