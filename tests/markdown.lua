vim.cmd.enew({ bang = true })
vim.bo.filetype = ""
-- Isolated config checks do not install Tree-sitter parsers.
vim.cmd("noautocmd setlocal filetype=markdown")
dofile(vim.fn.stdpath("config") .. "/after/ftplugin/markdown.lua")
local checkbox_mapping = vim.fn.maparg(vim.g.maplocalleader .. "x", "n", false, true)
assert(checkbox_mapping.buffer == 1 and checkbox_mapping.callback, "Markdown checkbox mapping")
vim.api.nvim_set_current_line("- [ ] task")
checkbox_mapping.callback()
assert(vim.api.nvim_get_current_line() == "- [x] task", "Check Markdown task")
checkbox_mapping.callback()
assert(vim.api.nvim_get_current_line() == "- [ ] task", "Uncheck Markdown task")
assert(vim.fn.maparg("gx", "n", false, true).buffer ~= 1, "Keep native gx")
assert(vim.wo.wrap and vim.wo.linebreak and vim.wo.breakindent, "Wrap Markdown in normal buffer")
assert(not vim.wo.spell, "Disable default Markdown spell underlines")
assert(vim.fn.maparg(vim.g.maplocalleader .. "v", "n") == "", "No reading-view mapping")
vim.bo.modified = false
vim.bo.filetype = "text"
assert(vim.fn.maparg(vim.g.maplocalleader .. "x", "n") == "", "Clean up Markdown checkbox mapping")
