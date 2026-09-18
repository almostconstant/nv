local treesitter = require("nv.treesitter")
require("nvim-treesitter").setup({
  install_dir = vim.fn.stdpath("data") .. "/site",
})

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
  pattern = treesitter.filetypes,
  desc = "Enable Tree-sitter highlighting",
  callback = enable_treesitter,
})
