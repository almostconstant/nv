vim.cmd.enew({ bang = true })
vim.bo.filetype = ""
vim.cmd("noautocmd setlocal filetype=markdown")
dofile(vim.fn.stdpath("config") .. "/after/ftplugin/markdown.lua")
local checkbox_mapping = vim.fn.maparg(vim.g.maplocalleader .. "x", "n", false, true)
vim.api.nvim_set_current_line("- [ ] task")
checkbox_mapping.callback()
assert(vim.api.nvim_get_current_line() == "- [x] task", "Check Markdown task")
checkbox_mapping.callback()
assert(vim.api.nvim_get_current_line() == "- [ ] task", "Uncheck Markdown task")
vim.bo.modified = false
vim.bo.filetype = "text"
assert(vim.fn.maparg(vim.g.maplocalleader .. "x", "n") == "", "Clean up Markdown checkbox mapping")
