require("mini.icons").setup()
vim.o.winbar = " %<%{v:lua.require'realm'.path()} %m"
vim.o.tabline = "%!v:lua.require'nv.tabline'.render()"
