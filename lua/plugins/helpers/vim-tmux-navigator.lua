return {
	"christoomey/vim-tmux-navigator",
	cmd = {
		"TmuxNavigateLeft",
		"TmuxNavigateDown",
		"TmuxNavigateUp",
		"TmuxNavigateRight",
		"TmuxNavigatePrevious",
		"TmuxNavigatorProcessList",
	},
	-- Alt+hjkl like tmux (tmux.conf hands them over); the plugin would also add its own Ctrl+hjkl maps
	init = function()
		vim.g.tmux_navigator_no_mappings = 1
	end,
	keys = {
		{ "<M-h>", "<cmd><C-U>TmuxNavigateLeft<cr>" },
		{ "<M-j>", "<cmd><C-U>TmuxNavigateDown<cr>" },
		{ "<M-k>", "<cmd><C-U>TmuxNavigateUp<cr>" },
		{ "<M-l>", "<cmd><C-U>TmuxNavigateRight<cr>" },
		-- { "<c-\\>", "<cmd><C-U>TmuxNavigatePrevious<cr>" },
	},
}
