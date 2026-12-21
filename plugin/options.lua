vim.opt.undofile = true
vim.opt.number = true
vim.opt.colorcolumn = "80"
vim.opt.showmatch = true
vim.opt.list = true
vim.opt.listchars = {
  eol = "↵",
  tab = "» ",
  trail = "·",
  nbsp = "␣",
}
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.fillchars:append({ vert = "┃" })
-- Tint the native ruler without replacing the stock statusline or its layout.
vim.o.rulerformat = "%$NvStatusRuler$" .. vim.api.nvim_get_option_info2("rulerformat", {}).default .. "%*"
vim.opt.expandtab = false
vim.opt.shiftwidth = 4
vim.opt.softtabstop = 0
vim.opt.tabstop = 4
vim.opt.mouse = "ar"
vim.opt.scrolloff = 5
vim.opt.wrap = false
