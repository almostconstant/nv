-- Run through tests/config.sh with the full plugin configuration loaded.
local files = require("mini.files")
local open = vim.fn.maparg("<Space>e", "n", false, true).callback
assert(type(open) == "function", "Explorer mapping must use Mini Files")
assert(not files.config.windows.preview, "Start with previews disabled")
assert(not files.config.options.use_as_default_explorer, "Keep netrw available")
assert(not files.config.options.permanent_delete, "Use recoverable trash")
assert(vim.fn.exists(":Explore") == 2, "Keep native explorer command")

vim.cmd.enew({ bang = true })
open()
assert(files.get_explorer_state().anchor == vim.uv.cwd(), "Unnamed buffers browse working directory")
assert(files.close())

local directory = vim.fn.tempname()
vim.fn.mkdir(directory)
local path = directory .. "/existing.lua"
vim.fn.writefile({ "-- explorer check" }, path)
vim.fn.writefile({}, directory .. "/.hidden")
for _, name in ipairs({ path, directory .. "/new.lua" }) do
  vim.cmd.edit(vim.fn.fnameescape(name))
  open()
  assert(files.get_explorer_state().anchor == directory, "Browse current file's parent, including unsaved files")
  assert(files.close())
end
vim.cmd.edit(vim.fn.fnameescape(path))
open()
local function has_hidden()
  return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find(".hidden", 1, true) ~= nil
end
local function press(key)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(key, true, false, true), "xt", false)
end
assert(has_hidden(), "Show hidden files initially")
press("g.")
assert(not has_hidden(), "Hide dotfiles on toggle")
press("g.")
assert(has_hidden(), "Restore dotfiles on toggle")
local windows = #files.get_explorer_state().windows
press("gp")
assert(#files.get_explorer_state().windows > windows, "Show preview on toggle")
assert(files.close())
open()
assert(#files.get_explorer_state().windows > windows, "Remember preview choice when reopening")
press("gp")
assert(#files.get_explorer_state().windows == windows, "Hide preview on toggle")
vim.api.nvim_win_set_cursor(0, { 1, 0 })
press("<C-n>")
assert(vim.api.nvim_win_get_cursor(0)[1] == 2, "Ctrl-n selects next entry")
press("<C-p>")
assert(vim.api.nvim_win_get_cursor(0)[1] == 1, "Ctrl-p selects previous entry")
press("<C-n>")
press("<C-y>")
assert(files.get_explorer_state() == nil, "Ctrl-y closes explorer after opening a file")
assert(vim.api.nvim_buf_get_name(0) == path, "Ctrl-y opens selected file")
vim.cmd.enew({ bang = true })
vim.fn.delete(directory, "rf")
