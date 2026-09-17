local render = require("nv.tabline").render
vim.cmd.enew({ bang = true })
assert(render():find("[No Name]", 1, true), "Label unnamed buffers")
vim.cmd.tabnew()
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. "%example.lua")
vim.cmd("noautocmd setlocal filetype=lua")
vim.bo.modified = true
local line = render()
assert(line:find("%1T%#TabLine#", 1, true), "Inactive tab is clickable and muted")
assert(line:find("%2T%#TabLineSel#", 1, true), "Current tab is clickable and accented")
assert(line:find(require("mini.icons").get("filetype", "lua"), 1, true), "Show filetype icon")
local text = vim.api.nvim_eval_statusline(vim.o.tabline, { use_tabline = true, maxwidth = 240 }).str
assert(text:find("%example.lua +", 1, true), "Escape filename percent signs and show modified flag")
vim.bo.modified = false
vim.cmd.tabclose()
assert(not render():find("%2T", 1, true), "Remove closed tabs")
