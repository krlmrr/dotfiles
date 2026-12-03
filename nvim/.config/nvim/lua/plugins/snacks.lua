local function project_root()
	return (vim.g.project_root or vim.fn.getcwd()):gsub("/$", "")
end

return {
	"folke/snacks.nvim",
	priority = 1000,
	lazy = false,
	opts = {
		picker = {
			enabled = true,
			exclude = { ".DS_Store" },
			layout = { layout = { backdrop = false } },
		},
		-- Markdown opens in zen (see autocmds.lua): a centred column instead of
		-- lines running the width of the display. The backdrop is an opaque
		-- window painted with Normal, hiding the full-width window underneath
		-- while keeping the editor background (no dimming).
		zen = {
			toggles = { dim = false },
			-- Keep lualine visible: its mode is the only cue that an operator
			-- like y is waiting for a motion.
			show = { statusline = true },
			win = {
				width = 100,
				backdrop = { transparent = false, blend = 99, win = { wo = { winhighlight = "Normal:Normal" } } },
			},
		},
	},
	keys = {
		{
			"<leader>z",
			function()
				Snacks.zen()
			end,
			desc = "Toggle [Z]en",
		},
		{
			"<leader>ff",
			function()
				Snacks.picker.files({ cwd = project_root(), hidden = true, ignored = true })
			end,
			desc = "[F]ind [F]iles",
		},
		{
			"<leader>gf",
			function()
				Snacks.picker.git_files()
			end,
			desc = "Search [G]it [F]iles",
		},
		{
			"<leader>?",
			function()
				Snacks.picker.recent()
			end,
			desc = "[?] Find recently opened files",
		},
		{
			"<leader><space>",
			function()
				Snacks.picker.files({ cwd = project_root(), hidden = true, ignored = true })
			end,
			desc = "[ ] Find files",
		},
		{
			"<leader>/",
			function()
				Snacks.picker.lines()
			end,
			desc = "[/] Fuzzily search in current buffer",
		},

		{
			"<leader>sg",
			function()
				Snacks.picker.grep({ cwd = project_root() })
			end,
			desc = "[S]earch by [G]rep",
		},
		{
			"<leader>sw",
			function()
				if vim.fn.expand("<cword>") == "" then
					Snacks.picker.grep({ cwd = project_root() })
				else
					Snacks.picker.grep_word({ cwd = project_root() })
				end
			end,
			desc = "[S]earch current [W]ord",
		},
		{
			"<leader>s/",
			function()
				Snacks.picker.grep_buffers()
			end,
			desc = "[S]earch [/] in Open Files",
		},

		{
			"<leader>sd",
			function()
				Snacks.picker.diagnostics()
			end,
			desc = "[S]earch [D]iagnostics",
		},
		{
			"<leader>sr",
			function()
				Snacks.picker.resume()
			end,
			desc = "[S]earch [R]esume",
		},
		{
			"<leader>sk",
			function()
				Snacks.picker.keymaps()
			end,
			desc = "[S]earch [K]eymaps",
		},
		{
			"<leader>sh",
			function()
				Snacks.picker.help()
			end,
			desc = "[S]earch [H]elp",
		},
		{
			"<leader>ss",
			function()
				Snacks.picker.pickers()
			end,
			desc = "[S]earch [S]elect picker",
		},
	},
}
