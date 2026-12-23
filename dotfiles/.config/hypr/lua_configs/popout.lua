-- Super+O (bound in keymaps.lua): shrink the window into the bottom-right corner and pin
-- it, so it stays on every workspace of its screen. The same key puts it back.

local SHARE, GAP = 0.4, 20 -- width as a share of the screen, and the gap to its edges
local before = {} -- address -> how the window was

local function toCorner(w, m)
	hl.dispatch(hl.dsp.window.move({
		window = w,
		x = math.floor(m.x + m.width / m.scale - w.size.x - GAP),
		y = math.floor(m.y + m.height / m.scale - w.size.y - GAP),
	}))
end

local function pop(w)
	if w.fullscreen ~= 0 then -- a fullscreen window can't be pinned
		hl.dispatch(hl.dsp.window.fullscreen({ window = w, action = "unset" }))
		w = hl.get_active_window()
	end
	local m = w.monitor
	before[w.address] = { floating = w.floating, monitor = m.name, at = w.at, size = w.size }
	local width = math.floor(m.width / m.scale * SHARE)
	hl.dispatch(hl.dsp.window.float({ window = w, action = "on" }))
	hl.dispatch(hl.dsp.window.resize({ window = w, x = width, y = math.floor(width * 9 / 16) }))
	toCorner(w, m)
	hl.dispatch(hl.dsp.window.pin({ window = w }))
	-- an app with a minimum size grows back a moment later, past the screen edge
	hl.timer(function()
		if w.mapped and w.pinned then
			toCorner(w, m)
		end
	end, { timeout = 200, type = "oneshot" })
end

local function unpop(w)
	local old = before[w.address]
	before[w.address] = nil
	hl.dispatch(hl.dsp.window.pin({ window = w }))
	if not old then -- pinned by a window rule, or popped before a config reload
		return
	end
	if not old.floating then
		hl.dispatch(hl.dsp.window.float({ window = w, action = "off" }))
		return
	end
	hl.dispatch(hl.dsp.window.resize({ window = w, x = old.size.x, y = old.size.y }))
	if w.monitor.name == old.monitor then
		hl.dispatch(hl.dsp.window.move({ window = w, x = old.at.x, y = old.at.y }))
	else -- dragged to the other screen meanwhile
		hl.dispatch(hl.dsp.window.center({ window = w }))
	end
end

return function()
	local w = hl.get_active_window()
	if w then
		(w.pinned and unpop or pop)(w)
	end
end
