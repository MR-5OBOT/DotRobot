-- Copy mode for plain kitty (kitty workflow.conf: Prefix+[ = Alt+Space then [): the terminal's
-- screen + scrollback opens in this nvim, starting at the cursor. Loads only there.
return {
	"mikesmithgh/kitty-scrollback.nvim",
	lazy = true,
	cmd = { "KittyScrollbackGenerateKittens", "KittyScrollbackCheckHealth" },
	event = { "User KittyScrollbackLaunch" },
	config = function()
		-- y / Y copy to the clipboard and close, like tmux's copy-pipe-and-cancel. The plugin
		-- only closes on yanks to "+", and a plain y would open its paste window instead.
		vim.keymap.set({ "n", "v" }, "y", '"+y')
		vim.keymap.set({ "n", "v" }, "Y", '"+Y')
		require("kitty-scrollback").setup({
			{ paste_window = { yank_register_enabled = false } },
		})
	end,
}
