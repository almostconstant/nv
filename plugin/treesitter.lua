vim.treesitter.language.register("bash", "sh")
vim.treesitter.language.register("javascript", "javascriptreact")
vim.treesitter.language.register("json", "jsonc")
vim.treesitter.language.register("terraform", "terraform-vars")
vim.treesitter.language.register("tsx", "typescriptreact")

local group = vim.api.nvim_create_augroup("nv.treesitter", { clear = true })

local function enable_treesitter()
  vim.treesitter.start()
  vim.wo.foldmethod = "expr"
  vim.wo.foldexpr = "v:lua.vim.treesitter.foldexpr()"
  vim.wo.foldlevel = 99
  vim.wo.foldcolumn = "1"
  vim.wo.foldtext = ""
  vim.opt_local.fillchars:append({
    fold = " ",
    foldopen = "",
    foldclose = "",
    foldsep = " ",
    foldinner = " ",
  })
end

vim.api.nvim_create_autocmd("FileType", {
  group = group,
  pattern = {
    "c", "css", "dockerfile", "go", "html", "javascript", "javascriptreact",
    "json", "jsonc", "lua", "markdown", "nix", "perl", "python", "rust",
    "sh", "sql", "terraform", "toml", "terraform-vars", "typescript",
    "typescriptreact", "yaml",
  },
  desc = "Enable Tree-sitter highlighting",
  callback = enable_treesitter,
})
