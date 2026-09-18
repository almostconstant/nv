vim.opt_local.wrap = true
vim.opt_local.linebreak = true
vim.opt_local.breakindent = true
vim.opt_local.spelllang = { "en", "nb" }
vim.opt_local.spell = false

local localleader = vim.g.maplocalleader
vim.keymap.set("n", localleader .. "w", "<Cmd>ToggleWrap<CR>", { buf = 0, desc = "Toggle wrapping" })
vim.keymap.set("n", localleader .. "s", "<Cmd>setlocal spell!<CR>", { buf = 0, desc = "Toggle spelling" })
vim.keymap.set("n", localleader .. "x", function()
  local line = vim.api.nvim_get_current_line()
  local toggled, changed = line:gsub("%[[xX]%]", "[ ]", 1)
  if changed == 0 then
    toggled, changed = line:gsub("%[ %]", "[x]", 1)
  end
  if changed > 0 then
    vim.api.nvim_set_current_line(toggled)
  end
end, { buf = 0, desc = "Toggle Markdown checkbox" })
vim.keymap.set("n", localleader .. "r", "<Cmd>Markview toggle<CR>", { buf = 0, desc = "Toggle Markdown rendering" })
vim.keymap.set("n", localleader .. "z", function()
  Snacks.zen()
end, { buf = 0, desc = "Toggle Markdown Zen view" })
vim.keymap.set("n", localleader .. "p", "<Cmd>LivePreview start<CR>", { buf = 0, desc = "Preview Markdown in browser" })
vim.keymap.set("n", localleader .. "P", "<Cmd>LivePreview close<CR>", { buf = 0, desc = "Stop browser preview" })

-- Restore options and mappings when buffer changes filetype.
local undo = "setlocal wrap< linebreak< breakindent< spelllang< spell<"
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "w"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "s"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "x"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "r"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "z"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "p"'
undo = undo .. ' | execute "silent! nunmap <buffer> " . g:maplocalleader . "P"'
vim.b.undo_ftplugin = vim.b.undo_ftplugin and vim.b.undo_ftplugin .. " | " .. undo or undo
