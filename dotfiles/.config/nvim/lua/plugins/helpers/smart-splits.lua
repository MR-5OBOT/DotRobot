-- Alt+hjkl: move between nvim splits, then on into the next kitty pane (or tmux pane).
-- kitty (workflow.conf) hands the keys to nvim via the IS_NVIM user var this plugin sets, so it
-- has to load at startup. Alt+Ctrl+hjkl stays kitty's (resizes the kitty pane).
local function move(dir)
	return function()
		require("smart-splits")["move_cursor_" .. dir]()
	end
end

return {
	"smart-splits-nvim/smart-splits.nvim",
	lazy = false,
	dependencies = {
		{ "smart-splits-nvim/backend-tmux", main = "smart-splits-backend-tmux" },
		{ "smart-splits-nvim/backend-kitty", main = "smart-splits-backend-kitty" },
	},
	opts = {
		move = { at_edge = "stop" },
		-- first whose detect() is true wins: tmux when inside tmux, else kitty. Neither (bare
		-- TTY): plain nvim split moves, without a warning on every start.
		mux = { backend = { "smart-splits-backend-tmux", "smart-splits-backend-kitty" }, warn_if_unusable = false },
	},
	keys = {
		{ "<M-h>", move("left"), desc = "Split/pane left" },
		{ "<M-j>", move("down"), desc = "Split/pane down" },
		{ "<M-k>", move("up"), desc = "Split/pane up" },
		{ "<M-l>", move("right"), desc = "Split/pane right" },
	},
}
