vim.opt_local.wrap = true
vim.opt_local.linebreak = true
vim.opt_local.breakindent = true
vim.opt_local.spelllang = { "en", "nb" }
vim.opt_local.spell = true

local undo = "setlocal wrap< linebreak< breakindent< spelllang< spell<"
vim.b.undo_ftplugin = vim.b.undo_ftplugin and vim.b.undo_ftplugin .. " | " .. undo or undo
