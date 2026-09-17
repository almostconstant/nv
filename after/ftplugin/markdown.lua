vim.opt_local.wrap = true
vim.opt_local.linebreak = true
vim.opt_local.breakindent = true
vim.opt_local.spelllang = { "en", "nb" }
vim.opt_local.spell = true

local localleader = vim.g.maplocalleader
vim.keymap.set("n", localleader .. "w", "<Cmd>ToggleWrap<CR>", { buf = 0, desc = "Toggle wrapping" })
vim.keymap.set("n", localleader .. "s", "<Cmd>setlocal spell!<CR>", { buf = 0, desc = "Toggle spelling" })

-- Restore options and mappings when buffer changes filetype.
local undo = "setlocal wrap< linebreak< breakindent< spelllang< spell<"
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "w"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "s"'
vim.b.undo_ftplugin = vim.b.undo_ftplugin and vim.b.undo_ftplugin .. " | " .. undo or undo
