local function vite_plus_root(dirname)
	local config = vim.fs.find({
		"vite.config.ts",
		"vite.config.mts",
		"vite.config.js",
		"vite.config.mjs",
	}, { upward = true, path = dirname })[1]

	if not config then
		return nil
	end

	local root = vim.fs.dirname(config)

	if vim.fn.executable(root .. "/node_modules/.bin/vp") ~= 1 then
		return nil
	end

	return root
end

return {
	"stevearc/conform.nvim",
	opts = {},
	config = function()
		require("conform").setup({
			formatters_by_ft = {
				lua = { "stylua" },
				html = { "prettier" },
				javascript = { "vp_fmt", "prettier", stop_after_first = true },
				typescript = { "vp_fmt", "prettier", stop_after_first = true },
				css = { "vp_fmt", "prettier", stop_after_first = true },
				-- Vue uses eslint_d which runs Prettier through ESLint (via eslint-plugin-prettier)
				-- This gives you: Prettier formatting + Tailwind class sorting + Vue template rules
				-- All in a single pass - no more cursor jumping!
				vue = { "eslint_d", "prettier", stop_after_first = true },
				json = { "vp_fmt", "prettier", stop_after_first = true },
				xml = { "xmlformat" },
				php = { "pint" },
				blade = { "blade-formatter", "pint", stop_after_first = true },
				rust = { "rustfmt" },
			},
			formatters = {
				vp_fmt = {
					command = function(_, ctx)
						local root = vite_plus_root(ctx.dirname)

						if not root then
							return "vp"
						end

						return root .. "/node_modules/.bin/vp"
					end,
					args = { "fmt", "--stdin-filepath", "$FILENAME" },
					stdin = true,
					cwd = function(_, ctx)
						return vite_plus_root(ctx.dirname)
					end,
					condition = function(_, ctx)
						return vite_plus_root(ctx.dirname) ~= nil
					end,
				},
				pint = {
					command = "vendor/bin/pint",
					args = { "$FILENAME" },
					stdin = false,
					condition = function()
						return vim.fn.executable(vim.fn.getcwd() .. "/vendor/bin/pint") == 1
					end,
				},
				prettier = {
					command = function()
						local local_prettier = vim.fn.getcwd() .. "/node_modules/.bin/prettier"
						if vim.fn.executable(local_prettier) == 1 then
							return local_prettier
						end
						return "prettier"
					end,
					prepend_args = { "--tab-width", "4" },
				},
				["blade-formatter"] = {
					command = function()
						local local_blade = vim.fn.getcwd() .. "/node_modules/.bin/blade-formatter"
						if vim.fn.executable(local_blade) == 1 then
							return local_blade
						end
						return "blade-formatter"
					end,
					args = {
						"--stdin",
						"--wrap-attributes",
						"force-expand-multiline",
						"--indent-size",
						"4",
						"--indent-inner-html",
					},
				},
				eslint_d = {
					command = "eslint_d",
					args = { "--fix-to-stdout", "--stdin", "--stdin-filename", "$FILENAME" },
					stdin = true,
					condition = function(_, ctx)
						return vim.fs.find({
							"eslint.config.js",
							"eslint.config.mjs",
							"eslint.config.cjs",
							".eslintrc.js",
							".eslintrc.json",
							".eslintrc.yml",
							".eslintrc.yaml",
							".eslintrc",
						}, { upward = true, path = ctx.dirname })[1] ~= nil
					end,
					cwd = require("conform.util").root_file({
						"eslint.config.js",
						"eslint.config.mjs",
						"eslint.config.cjs",
						".eslintrc.js",
						".eslintrc.json",
						".eslintrc.yml",
						".eslintrc.yaml",
						".eslintrc",
						"package.json",
					}),
				},
			},
			format_after_save = {
				lsp_fallback = true,
			},
		})

		vim.keymap.set({ "n", "v" }, "<leader>cf", function()
			require("conform").format({ lsp_fallback = true })
		end, { desc = "Format file" })

		-- NOTE: The old BufWritePost autocmd for eslint --fix has been removed.
		-- ESLint now runs through conform via eslint_d, which includes Prettier
		-- via eslint-plugin-prettier. This eliminates the double-format and cursor jumping.
	end,
}
