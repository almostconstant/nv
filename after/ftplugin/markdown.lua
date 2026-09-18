-- Native source-view defaults; reading mode changes only its own window.
vim.opt_local.wrap = false
vim.opt_local.linebreak = false
vim.opt_local.breakindent = false
vim.opt_local.spelllang = { "en", "nb" }
vim.opt_local.spell = false

local localleader = vim.g.maplocalleader
vim.keymap.set("n", localleader .. "w", "<Cmd>ToggleWrap<CR>", { buf = 0, desc = "Toggle wrapping" })
vim.keymap.set("n", localleader .. "s", "<Cmd>setlocal spell!<CR>", { buf = 0, desc = "Toggle spelling" })
vim.keymap.set("n", localleader .. "r", require("nv.markdown").toggle, { buf = 0, desc = "Toggle Markdown reading mode" })
vim.keymap.set("n", localleader .. "p", "<Cmd>LivePreview start<CR>", { buf = 0, desc = "Preview Markdown in browser" })
vim.keymap.set("n", localleader .. "P", "<Cmd>LivePreview close<CR>", { buf = 0, desc = "Stop browser preview" })

-- Restore options and mappings when buffer changes filetype.
local undo = "setlocal wrap< linebreak< breakindent< spelllang< spell<"
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "w"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "s"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "r"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "p"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "P"'
vim.b.undo_ftplugin = vim.b.undo_ftplugin and vim.b.undo_ftplugin .. " | " .. undo or undo
