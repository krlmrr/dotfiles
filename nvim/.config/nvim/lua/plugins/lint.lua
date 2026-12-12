return {
	"mfussenegger/nvim-lint",
	ft = { "php" }, -- Only load for filetypes with configured linters

	config = function()
		lint = require("lint")

		lint.linters_by_ft = {
			php = { "phpstan" },
		}

		function phpstan_installed()
			phpstan = lint.linters.phpstan
			cmd = type(phpstan.cmd) == "function" and phpstan.cmd() or phpstan.cmd
			return vim.fn.executable(cmd) == 1
		end

		vim.api.nvim_create_autocmd({ "BufWritePost" }, {
			callback = function()
				if phpstan_installed() then
					lint.try_lint()
				end
			end,
		})
	end,
}
