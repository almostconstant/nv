local lint = require("lint")

lint.linters_by_ft = {
  dockerfile = { "hadolint" },
  sh = { "shellcheck" },
  sql = { "sqlfluff" },
  terraform = { "tflint" },
}

local group = vim.api.nvim_create_augroup("nv.lint", { clear = true })

vim.api.nvim_create_autocmd("BufWritePost", {
  group = group,
  desc = "Lint saved buffer",
  callback = function()
    lint.try_lint()
  end,
})
