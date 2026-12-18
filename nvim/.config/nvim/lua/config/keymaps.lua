-- Disable space in normal/visual mode
vim.keymap.set({ "n", "v" }, "<Space>", "<Nop>", { silent = true })

-- Clear search highlight
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })

-- Exit insert mode
vim.keymap.set("i", "jj", "<ESC>", { desc = "Exit insert mode" })

-- Commenting. gc, gcc and <leader>gcc comment the current line and save; gc on a
-- visual selection comments it and saves. Bare gc waits out timeoutlen to see if
-- a second c is coming. The returned keys run after the comment operator finishes.
local function comment(motion, save)
	return function()
		return require("vim._comment").operator() .. motion .. (save and "<Cmd>w<CR>" or "")
	end
end
vim.keymap.set("n", "gc", comment("_", true), { expr = true, desc = "Comment line and save" })
vim.keymap.set("n", "gcc", comment("_", true), { expr = true, desc = "Comment line and save" })
vim.keymap.set("n", "<leader>gcc", comment("_", true), { expr = true, desc = "Comment line and save" })
vim.keymap.set("x", "gc", comment("", true), { expr = true, desc = "Comment selection and save" })
-- cmd+/ like VS Code, without saving. Ghostty leaves cmd+/ unbound, so it reaches Neovim as <D-/>.
vim.keymap.set("n", "<D-/>", comment("_", false), { expr = true, desc = "Toggle comment" })
vim.keymap.set("x", "<D-/>", comment("", false), { expr = true, desc = "Toggle comment" })

-- Command mode shortcut
vim.keymap.set("n", ";", ":", { noremap = true, desc = "Command mode" })

-- Add punctuation at end of line and save
vim.keymap.set("i", ";;", "<Esc>A;<Esc><Cmd>w<CR>", { desc = "Add semicolon at end and save" })
vim.keymap.set("i", ",,", "<Esc>A,<Esc><Cmd>w<CR>", { desc = "Add comma at end and save" })
vim.keymap.set("n", ";;", "A;<Esc><Cmd>w<CR>", { desc = "Add semicolon at end and save" })
vim.keymap.set("n", ",,", "A,<Esc><Cmd>w<CR>", { desc = "Add comma at end and save" })
vim.keymap.set("n", "..", "A.<Esc><Cmd>w<CR>", { desc = "Add period at end and save" })

-- Toggle inlay hints
vim.keymap.set("n", "<leader>th", function()
	vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())
end, { desc = "[T]oggle inlay [H]ints" })

-- Diagnostics
local function show_diagnostic_float(diagnostic, bufnr)
	if diagnostic then
		vim.diagnostic.open_float({ bufnr = bufnr, scope = "cursor", focus = false })
	end
end
vim.keymap.set("n", "[d", function()
	vim.diagnostic.jump({ count = -1, on_jump = show_diagnostic_float })
end, { desc = "Go to previous diagnostic message" })
vim.keymap.set("n", "]d", function()
	vim.diagnostic.jump({ count = 1, on_jump = show_diagnostic_float })
end, { desc = "Go to next diagnostic message" })

-- Terminal (floating terminal is in floatterm.lua plugin)
-- Esc exits terminal mode for non-floating terminals
vim.keymap.set("t", "<Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

-- Neo-tree
vim.keymap.set("n", "<leader>e", "<cmd>Neotree toggle<cr>", { desc = "Toggle file tree" })

-- Window navigation
vim.keymap.set("n", "<C-h>", "<C-w>h", { desc = "Move to left window" })
vim.keymap.set("n", "<C-j>", "<C-w>j", { desc = "Move to bottom window" })
vim.keymap.set("n", "<C-k>", "<C-w>k", { desc = "Move to top window" })
vim.keymap.set("n", "<C-l>", "<C-w>l", { desc = "Move to right window" })

-- Buffers and windows
local function close_split()
	if vim.fn.getcmdwintype() ~= "" then
		return
	end
	if vim.bo.filetype == "dashboard" or vim.bo.filetype == "neo-tree" then
		return
	end
	-- Count non-neo-tree windows
	local real_wins = 0
	for _, win in ipairs(vim.api.nvim_list_wins()) do
		local buf = vim.api.nvim_win_get_buf(win)
		local ft = vim.bo[buf].filetype
		if ft ~= "neo-tree" then
			real_wins = real_wins + 1
		end
	end
	if real_wins > 1 then
		vim.cmd("close")
	else
		vim.cmd("Neotree close")
		vim.cmd("enew")
		pcall(vim.cmd, "bd#")
		vim.cmd("Dashboard")
	end
end

vim.keymap.set("n", "<leader>w", close_split, { desc = "Close split (or return to dashboard)" })

vim.keymap.set("n", "<C-w>", function()
	if vim.fn.getcmdwintype() ~= "" then
		return
	end
	if vim.bo.filetype == "dashboard" or vim.bo.filetype == "neo-tree" then
		return
	end
	local editor_wins = 0
	for _, win in ipairs(vim.api.nvim_list_wins()) do
		local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
		local floating = vim.api.nvim_win_get_config(win).relative ~= ""
		if ft ~= "neo-tree" and not floating then
			editor_wins = editor_wins + 1
		end
	end
	if editor_wins > 1 then
		vim.cmd("close")
	else
		Snacks.bufdelete()
	end
	if vim.bo.buftype ~= "" or vim.api.nvim_buf_get_name(0) == "" then
		vim.cmd("Neotree focus")
	end
end, { desc = "Close split or buffer, focus the file tree once none are left" })

vim.keymap.set({ "n", "i", "v" }, "<C-s>", "<cmd>w<cr><esc>", { desc = "Save file" })
vim.keymap.set({ "n", "i", "v" }, "<D-s>", "<cmd>w<cr><esc>", { desc = "Save file" })
vim.keymap.set("x", "<D-c>", '"+y', { desc = "Copy selection" })
vim.keymap.set("n", "<D-z>", "u", { desc = "Undo" })
vim.keymap.set("i", "<D-z>", "<C-o>u", { desc = "Undo" })
vim.keymap.set("x", "<D-z>", "<Esc>u", { desc = "Undo" })
vim.keymap.set("n", "<S-D-z>", "<C-r>", { desc = "Redo" })
vim.keymap.set("i", "<S-D-z>", "<C-o><C-r>", { desc = "Redo" })
vim.keymap.set("x", "<S-D-z>", "<Esc><C-r>", { desc = "Redo" })

vim.keymap.set("n", "<D-Left>", "^", { desc = "Start of line" })
vim.keymap.set("n", "<D-Right>", "$", { desc = "End of line" })
vim.keymap.set("x", "<D-Left>", "^", { desc = "Start of line" })
vim.keymap.set("x", "<D-Right>", "g_", { desc = "End of line" })
vim.keymap.set("i", "<D-Left>", "<C-o>^", { desc = "Start of line" })
vim.keymap.set("i", "<D-Right>", "<End>", { desc = "End of line" })
vim.keymap.set("n", "<S-D-Left>", "v^", { desc = "Select to start of line" })
vim.keymap.set("n", "<S-D-Right>", "vg_", { desc = "Select to end of line" })
vim.keymap.set("x", "<S-D-Left>", "^", { desc = "Select to start of line" })
vim.keymap.set("x", "<S-D-Right>", "g_", { desc = "Select to end of line" })
vim.keymap.set("i", "<S-D-Left>", "<Esc>v^", { desc = "Select to start of line" })
vim.keymap.set("i", "<S-D-Right>", "<Esc>`^vg_", { desc = "Select to end of line" })
vim.keymap.set("n", "<C-CR>", "o", { desc = "New line below" })
vim.keymap.set("i", "<C-CR>", "<C-o>o", { desc = "New line below" })
vim.keymap.set("n", "<C-S-CR>", "O", { desc = "New line above" })
vim.keymap.set("i", "<C-S-CR>", "<C-o>O", { desc = "New line above" })

-- Restart neovim (saves files, reopens current file in project root)
vim.keymap.set("n", "<leader>rc", function()
	local file = vim.fn.expand("%:p")
	-- Find project root by looking for .git
	local git_root = vim.fn.systemlist("git rev-parse --show-toplevel")[1]
	local root = (vim.v.shell_error == 0 and git_root) or vim.fn.getcwd()
	vim.cmd("wa")
	local pane = vim.env.HERDR_PANE_ID
	if not pane then
		vim.notify("Not running inside herdr", vim.log.levels.ERROR)
		return
	end
	local cmd = " nvr " .. vim.fn.shellescape(root)
	if file ~= "" then
		cmd = cmd .. " " .. vim.fn.shellescape(file)
	end
	local pane_arg = vim.fn.shellescape(pane)
	vim.fn.jobstart(
		"sleep 0.1 && herdr pane send-text "
			.. pane_arg
			.. " "
			.. vim.fn.shellescape(cmd)
			.. " && herdr pane send-keys "
			.. pane_arg
			.. " enter",
		{ detach = true }
	)
	vim.cmd("qa!")
end, { desc = "Restart nvim" })

-- New vertical split, then pick a file into it
vim.keymap.set("n", "<leader>v", function()
	vim.cmd("rightbelow vnew")
	local new_buf = vim.api.nvim_get_current_buf()
	Snacks.picker.files({
		hidden = true,
		cwd = vim.fn.getcwd(),
		on_close = function()
			vim.schedule(function()
				if vim.api.nvim_buf_is_valid(new_buf) and vim.api.nvim_buf_get_name(new_buf) == "" then
					vim.api.nvim_buf_delete(new_buf, { force = true })
				end
			end)
		end,
	})
end, { desc = "New vertical split" })

-- Auto-indent on empty line
vim.keymap.set("n", "i", function()
	if vim.fn.getline(".") == "" then
		return '"_cc'
	else
		return "i"
	end
end, { expr = true, noremap = true, desc = "Insert (auto-indent on empty)" })

-- Smart o/O (reuse blank lines)
vim.keymap.set("n", "o", function()
	local next_line = vim.fn.getline(vim.fn.line(".") + 1)
	if next_line == "" then
		return 'j"_cc'
	else
		return "o"
	end
end, { expr = true, noremap = true, desc = "New line below (reuse blank)" })

vim.keymap.set("n", "O", function()
	local prev_line = vim.fn.getline(vim.fn.line(".") - 1)
	if prev_line == "" then
		return 'k"_cc'
	else
		return "O"
	end
end, { expr = true, noremap = true, desc = "New line above (reuse blank)" })

-- Auto-indent on paste
vim.keymap.set("n", "p", "p`[v`]=", { noremap = true, silent = true, desc = "Paste and indent" })
vim.keymap.set("n", "P", "P`[v`]=", { noremap = true, silent = true, desc = "Paste before and indent" })

-- Move to first non-blank after j/k
vim.keymap.set("n", "j", "j_", { noremap = true, silent = true, desc = "Down and first non-blank" })
vim.keymap.set("n", "k", "k_", { noremap = true, silent = true, desc = "Up and first non-blank" })
vim.keymap.set("n", "<Down>", "j_", { noremap = true, silent = true, desc = "Down and first non-blank" })
vim.keymap.set("n", "<Up>", "k_", { noremap = true, silent = true, desc = "Up and first non-blank" })

-- PHP dd() wrapper
vim.keymap.set("n", "<leader>dd", function()
	local line = vim.api.nvim_get_current_line()
	local indent = line:match("^(%s*)")
	local content = line:gsub("^%s*", ""):gsub(";%s*$", "")
	vim.api.nvim_set_current_line(indent .. "dd(" .. content .. ");")
end, { desc = "Wrap line with dd()" })

vim.keymap.set("n", "cc", '"_cc', { desc = "Change line without yanking" })
