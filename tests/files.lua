-- Run through tests/config.sh with the full plugin configuration loaded.
local files = require("mini.files")
local pick = require("mini.pick")
for _, background in ipairs({ "light", "dark" }) do
  vim.o.background = background
  vim.cmd.colorscheme("catppuccin")
  local expected = background == "light" and 0xe6e9ef or 0x313244
  for _, group in ipairs({ "MiniFilesNormal", "MiniFilesBorder", "MiniFilesBorderModified", "MiniFilesTitle", "MiniFilesTitleFocused" }) do
    assert(vim.api.nvim_get_hl(0, { name = group, link = false }).bg == expected, group .. " keeps soft background after theme reload")
  end
  assert(vim.api.nvim_get_hl(0, { name = "MiniFilesCursorLine", link = false }).bg ~= expected, "Keep cursor row distinct")
  for group, target in pairs({
    NormalFloat = "MiniFilesNormal",
    MiniClueBorder = "MiniFilesBorder",
    MiniClueDescGroup = "MiniFilesTitleFocused",
    MiniClueDescSingle = "MiniFilesNormal",
    MiniClueNextKey = "MiniFilesTitleFocused",
    MiniClueNextKeyWithPostkeys = "MiniFilesBorderModified",
    MiniClueSeparator = "MiniFilesBorder",
    MiniClueTitle = "MiniFilesTitleFocused",
    MiniNotifyNormal = "MiniFilesNormal",
    MiniNotifyBorder = "MiniFilesBorder",
    MiniNotifyTitle = "MiniFilesTitleFocused",
    MiniNotifyLspProgress = "MiniFilesNormal",
    MiniPickNormal = "MiniFilesNormal",
    MiniPickBorder = "MiniFilesBorder",
    MiniPickBorderBusy = "MiniFilesBorderModified",
    MiniPickBorderText = "MiniFilesTitleFocused",
    MiniPickPrompt = "MiniFilesTitleFocused",
    MiniPickMatchCurrent = "MiniFilesCursorLine",
    MiniPickPreviewLine = "MiniFilesCursorLine",
  }) do
    assert(vim.deep_equal(vim.api.nvim_get_hl(0, { name = group, link = false }), vim.api.nvim_get_hl(0, { name = target, link = false })), group .. " matches explorer styling")
  end
end

local deep = vim.fn.maparg("<Space>fF", "n", false, true).callback
assert(type(deep) == "function", "Deep realm file mapping must exist")
local cli, notify, realm = pick.builtin.cli, vim.notify, vim.env.MONARCH_REALM_ROOT
local command, warning
pick.builtin.cli = function(opts) command = opts.command end
vim.notify = function(message) warning = message end
vim.env.MONARCH_REALM_ROOT = nil
deep()
assert(warning == "Deep file search requires a Monarch realm", "Reject deep search outside a realm")
vim.env.MONARCH_REALM_ROOT = vim.uv.cwd()
deep()
assert(vim.deep_equal(command, {
  "rg", "--files", "--color=never", "--no-ignore-vcs", "--glob", "!**/node_modules/**", "--glob", "!**/.venv/**",
}), "Deep search includes Git-ignored files but excludes dependency trees")
pick.builtin.cli, vim.notify, vim.env.MONARCH_REALM_ROOT = cli, notify, realm

local open = vim.fn.maparg("<Space>e", "n", false, true).callback
assert(type(open) == "function", "Explorer mapping must use Mini Files")
assert(not files.config.windows.preview, "Start with previews disabled")
assert(files.config.options.use_as_default_explorer, "Use Mini Files for local directories")
local remote_handlers = vim.api.nvim_get_autocmds({ group = "Network", event = "BufReadCmd" })
assert(vim.iter(remote_handlers):any(function(handler)
  return handler.pattern == "scp://*"
end), "Keep netrw remote reads registered")
assert(not files.config.options.permanent_delete, "Use recoverable trash")
assert(vim.fn.exists(":Explore") == 2, "Keep native explorer command")

vim.cmd.enew({ bang = true })
open()
assert(files.get_explorer_state().anchor == vim.uv.cwd(), "Unnamed buffers browse working directory")
assert(files.close())

local directory = vim.fn.tempname()
vim.fn.mkdir(directory)
vim.cmd.edit(vim.fn.fnameescape(directory))
assert(vim.wait(1000, function() return files.get_explorer_state() ~= nil end), "Directory edits open Mini Files")
assert(files.get_explorer_state().anchor == directory, "Default explorer opens requested directory")
assert(files.close())
vim.cmd.enew({ bang = true })
local path = directory .. "/existing file.lua"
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
local ui_open, notify, get_entry = vim.ui.open, vim.notify, files.get_fs_entry
local opened, reported
vim.ui.open = function(selected) opened = selected; return {} end
press("gx")
assert(opened == path, "Open selected path, including spaces, in default app")
assert(files.get_explorer_state(), "External opening keeps explorer open")
vim.ui.open = function() return nil, "No opener configured" end
vim.notify = function(message, level) reported = { message, level } end
press("gx")
assert(vim.deep_equal(reported, { "No opener configured", vim.log.levels.ERROR }), "Report missing opener")
files.get_fs_entry = function() return nil end
opened = nil
vim.ui.open = function(selected) opened = selected end
press("gx")
assert(opened == nil, "Ignore lines without filesystem entries")
vim.ui.open, vim.notify, files.get_fs_entry = ui_open, notify, get_entry
press("<C-y>")
assert(files.get_explorer_state() == nil, "Ctrl-y closes explorer after opening a file")
assert(vim.api.nvim_buf_get_name(0) == path, "Ctrl-y opens selected file")
vim.cmd.enew({ bang = true })
for _, buf in ipairs(vim.api.nvim_list_bufs()) do
  if vim.api.nvim_buf_get_name(buf):sub(1, #directory + 1) == directory .. "/" then
    vim.api.nvim_buf_delete(buf, { force = true })
  end
end
vim.fn.delete(directory, "rf")
