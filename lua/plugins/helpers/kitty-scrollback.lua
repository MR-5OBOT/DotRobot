-- Copy mode for plain kitty (kitty workflow.conf: Prefix+[ = Alt+Space then [). Only
-- installed here: that nvim runs its own small config (DotRobot kitty/scrollback.lua) to
-- open faster, so y / Y and the plugin's setup live there.
return {
	"mikesmithgh/kitty-scrollback.nvim",
	lazy = true,
	cmd = { "KittyScrollbackGenerateKittens", "KittyScrollbackCheckHealth" },
}
