vim.opt_local.wrap = true
vim.opt_local.linebreak = true
vim.opt_local.breakindent = true
vim.opt_local.spelllang = { "en", "nb" }
vim.opt_local.spell = true

local localleader = vim.g.maplocalleader
vim.keymap.set("n", localleader .. "w", "<Cmd>ToggleWrap<CR>", { buf = 0, desc = "Toggle wrapping" })
vim.keymap.set("n", localleader .. "s", "<Cmd>setlocal spell!<CR>", { buf = 0, desc = "Toggle spelling" })
vim.keymap.set("n", localleader .. "r", "<Cmd>Markview toggle<CR>", { buf = 0, desc = "Toggle Markdown rendering" })
vim.keymap.set("n", localleader .. "p", "<Cmd>LivePreview start<CR>", { buf = 0, desc = "Preview Markdown in browser" })
vim.keymap.set("n", localleader .. "P", "<Cmd>LivePreview close<CR>", { buf = 0, desc = "Stop browser preview" })

vim.keymap.set("n", localleader .. "v", function()
  local misc = require("mini.misc")
  if misc.zoom(0, { width = 80 + misc.get_gutter_width(), border = "rounded", title = " Markdown " }) then
    vim.wo.wrap = true
    vim.wo.linebreak = true
    vim.wo.breakindent = true
  end
end, { buf = 0, desc = "Toggle 80-column reading view" })

-- Restore options and mappings when buffer changes filetype.
local undo = "setlocal wrap< linebreak< breakindent< spelllang< spell<"
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "w"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "s"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "r"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "p"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "P"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "v"'
vim.b.undo_ftplugin = vim.b.undo_ftplugin and vim.b.undo_ftplugin .. " | " .. undo or undo
