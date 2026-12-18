-- Store initial working directory before any autocmds change it
vim.g.project_root = vim.fn.getcwd()

-- Set project root and show dashboard when opening a directory
vim.api.nvim_create_autocmd("VimEnter", {
	callback = function()
		local arg = vim.fn.argv(0)
		if arg ~= "" then
			-- Get absolute path without trailing slash
			local abs_arg = vim.fn.fnamemodify(arg, ":p"):gsub("/$", "")
			if vim.fn.isdirectory(abs_arg) == 1 then
				-- Directory passed: set as cwd and show dashboard
				vim.cmd("bd")
				vim.cmd("cd " .. vim.fn.fnameescape(abs_arg))
				vim.g.project_root = abs_arg
				require("dashboard"):instance()
			else
				-- File passed: find project root (git) or use file's parent
				local file_dir = vim.fn.fnamemodify(abs_arg, ":h")
				local git_root =
					vim.fn.systemlist("git -C " .. vim.fn.shellescape(file_dir) .. " rev-parse --show-toplevel")[1]
				local dir = (vim.v.shell_error == 0 and git_root and vim.fn.isdirectory(git_root) == 1) and git_root
					or file_dir
				if vim.fn.isdirectory(dir) == 1 then
					vim.cmd("cd " .. vim.fn.fnameescape(dir))
					vim.g.project_root = dir
				end
			end
		end
	end,
})

-- Close neo-tree before quitting the last editor window, so :q quits nvim (and shows the
-- save prompt for modified buffers) instead of neo-tree re-splitting the file
vim.api.nvim_create_autocmd("QuitPre", {
	callback = function()
		local current = vim.api.nvim_get_current_win()
		for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
			local floating = vim.api.nvim_win_get_config(win).relative ~= ""
			local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
			if win ~= current and not floating and ft ~= "neo-tree" then
				return
			end
		end
		vim.cmd("Neotree close")
	end,
})

-- Show winbar only when multiple editor splits exist (excludes neo-tree)
vim.api.nvim_create_autocmd({ "WinEnter", "BufWinEnter", "WinNew", "WinClosed" }, {
	callback = function()
		vim.schedule(function()
			local wins = vim.api.nvim_tabpage_list_wins(0)
			local editor_wins = {}
			for _, win in ipairs(wins) do
				if vim.api.nvim_win_is_valid(win) then
					local cfg = vim.api.nvim_win_get_config(win)
					local buf = vim.api.nvim_win_get_buf(win)
					local ft = vim.bo[buf].filetype
					if cfg.relative == "" and ft ~= "neo-tree" then
						table.insert(editor_wins, win)
					end
				end
			end
			for _, win in ipairs(editor_wins) do
				pcall(function()
					if #editor_wins > 1 then
						vim.wo[win].winbar = "  %t"
					else
						vim.wo[win].winbar = ""
					end
				end)
			end
		end)
	end,
})

-- Force 4-space indentation for all filetypes
vim.api.nvim_create_autocmd("FileType", {
	pattern = "*",

	callback = function()
		vim.opt_local.tabstop = 4
		vim.opt_local.shiftwidth = 4
		vim.opt_local.softtabstop = 4
		vim.opt_local.expandtab = true
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	pattern = "*",

	callback = function()
		vim.opt_local.formatoptions:remove({ "r", "o" })
	end,
})

-- Highlight on yank
local highlight_group = vim.api.nvim_create_augroup("YankHighlight", { clear = true })
vim.api.nvim_create_autocmd("TextYankPost", {
	callback = function()
		(vim.hl.hl_op or vim.hl.on_yank)()
	end,

	group = highlight_group,
	pattern = "*",
})

-- Terminal settings
vim.api.nvim_create_autocmd("TermOpen", {
	callback = function()
		vim.opt_local.number = false
		vim.opt_local.relativenumber = false
		vim.opt_local.statuscolumn = ""
	end,
})

-- Show "Saved." on file write
vim.api.nvim_create_autocmd("BufWritePost", {
	group = vim.api.nvim_create_augroup("SavedMessage", { clear = true }),
	callback = function()
		vim.cmd('echo "Saved."')
	end,
})

vim.api.nvim_create_autocmd({ "BufWinEnter", "QuitPre" }, {
	group = vim.api.nvim_create_augroup("RelativeBufferNames", { clear = true }),

	callback = function()
		vim.cmd("noautocmd silent! cd .")
	end,
})

vim.api.nvim_create_autocmd("BufWritePre", {
	group = vim.api.nvim_create_augroup("function-spacing", { clear = true }),

	callback = function(args)
		require("config.function-spacing").apply(args.buf)
	end,
})

-- Lazy: highlight the current line and hide the cursor, like the dashboard and neo-tree
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("LazyCursor", { clear = true }),
	pattern = "lazy",

	callback = function(args)
		local cursor = require("config.cursor")
		vim.wo.cursorline = true
		cursor.hide()
		vim.api.nvim_create_autocmd("WinEnter", { buffer = args.buf, callback = cursor.hide })
		vim.api.nvim_create_autocmd({ "WinLeave", "BufWipeout" }, { buffer = args.buf, callback = cursor.show })

		-- Start on the first plugin, not the blank line above the buttons
		local win = vim.api.nvim_get_current_win()
		local function to_first_plugin(tries)
			local view = require("lazy.view").view
			local locations = view and view.render and view.render.locations
			local first = locations and locations[1]
			if not first then
				if tries > 0 then
					vim.defer_fn(function()
						to_first_plugin(tries - 1)
					end, 20)
				end
				return
			end
			if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_cursor(win)[1] < first.from then
				vim.api.nvim_win_set_cursor(win, { first.from, 0 })
			end
		end
		vim.schedule(function()
			to_first_plugin(10)
		end)
	end,
})
