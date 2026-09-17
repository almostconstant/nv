-- Run through tests/config.sh with the full plugin configuration loaded.
local files = require("mini.files")
local open = vim.fn.maparg("<Space>e", "n", false, true).callback
assert(type(open) == "function", "Explorer mapping must use Mini Files")
assert(files.config.windows.preview, "Enable previews")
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
for _, name in ipairs({ path, directory .. "/new.lua" }) do
  vim.cmd.edit(vim.fn.fnameescape(name))
  open()
  assert(files.get_explorer_state().anchor == directory, "Browse current file's parent, including unsaved files")
  assert(files.close())
end
vim.cmd.enew({ bang = true })
vim.fn.delete(directory, "rf")
