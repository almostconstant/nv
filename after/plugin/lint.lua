local lint = require("lint")

lint.linters_by_ft = {
  dockerfile = { "hadolint" },
  sh = { "shellcheck" },
  sql = { "sqlfluff" },
  terraform = { "tflint" },
}

local group = vim.api.nvim_create_augroup("nv.lint", { clear = true })

local function lint_buffer()
  -- Find project-local linter config from the saved file, not Neovim's launch directory.
  local path = vim.api.nvim_buf_get_name(0)
  lint.try_lint(nil, { cwd = vim.fs.dirname(path) })
end

vim.api.nvim_create_autocmd("BufWritePost", {
  group = group,
  desc = "Lint saved buffer",
  callback = lint_buffer,
})
