require("mini.icons").setup()
vim.o.winbar = " %<%{v:lua.require'nv.realm'.path()} %m"
vim.o.tabline = "%!v:lua.require'nv.tabline'.render()"
