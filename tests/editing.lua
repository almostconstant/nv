vim.cmd.enew({ bang = true })
assert(vim.fn.maparg("<Space>y", "x") == [["+y]], "Yank selection to clipboard without extra plus key")
assert(vim.fn.maparg("<Space>yy", "n") == [["+yy]], "Yank line to clipboard without extra plus key")
assert(vim.fn.maparg("<Space>+y", "x") == "" and vim.fn.maparg("<Space>+yy", "n") == "", "Remove old clipboard mappings")
local commands = vim.api.nvim_get_commands({})
for _, name in ipairs({ "Shell", "Task", "Just" }) do
  assert(not commands[name], "Do not register :" .. name)
end
assert(vim.fn.maparg("<Space>ts", "n") == "" and vim.fn.maparg("<Space>tt", "n") == "", "Leave former shell keys unassigned")
local notify = require("mini.notify")
assert(notify.config.window.winblend == 0, "Match explorer background without additional blending")
assert(vim.fn.maparg("<Space>fn", "n", false, true).callback == notify.show_history, "Expose notification history")
vim.notify("nv notification check", vim.log.levels.WARN)
assert(vim.wait(1000, function()
  return vim.iter(notify.get_all()):any(function(item)
    return item.msg == "nv notification check" and item.hl_group == "DiagnosticWarn"
  end)
end), "Route notifications through Mini Notify and retain warning styling")
notify.clear()
assert(MiniAlign and MiniSurround and MiniMove and MiniSplitjoin and MiniClue, "Load editing modules")
assert(vim.fn.maparg("gA", "x") ~= "", "Map alignment preview")
assert(vim.iter(MiniClue.config.triggers):any(function(trigger) return trigger.keys == "<LocalLeader>" end), "Clue local leader")
assert(MiniSurround.config.mappings.add == "sa", "Use surround defaults")
assert(MiniMove.config.mappings.down == "<M-j>", "Use move defaults")
assert(MiniSplitjoin.config.mappings.toggle == "gS", "Map split/join toggle")
assert(vim.fn.maparg("sa", "n") ~= "", "Map surround")
assert(vim.fn.maparg("gS", "n") ~= "", "Map split/join")

assert(MiniGit and MiniDiff and MiniDiff.config.view.style == "sign", "Show Git changes in the sign column")
assert(vim.fn.maparg("<Space>gp", "n", false, true).callback == MiniDiff.toggle_overlay, "Preview Git changes")
vim.api.nvim_buf_set_lines(0, 0, -1, false, { "word" })
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.api.nvim_feedkeys("saiw)", "xt", false)
assert(vim.api.nvim_get_current_line() == "(word)", "Add surrounding through clue trigger")

vim.api.nvim_buf_set_lines(0, 0, -1, false, { "a = 1", "long = 2" })
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("VjgA=<CR><Esc>", true, false, true), "xt", false)
assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), { "a    = 1", "long = 2" }), "Align assignments through preview mapping")

vim.api.nvim_buf_set_lines(0, 0, -1, false, { "one", "two" })
vim.api.nvim_win_set_cursor(0, { 1, 0 })
MiniMove.move_line("down")
assert(vim.api.nvim_buf_get_lines(0, 0, -1, false)[1] == "two", "Move line")

vim.api.nvim_buf_set_lines(0, 0, -1, false, { "f(a, b)" })
vim.api.nvim_win_set_cursor(0, { 1, 2 })
MiniSplitjoin.toggle()
assert(#vim.api.nvim_buf_get_lines(0, 0, -1, false) > 1, "Split arguments")
MiniSplitjoin.toggle()
assert(#vim.api.nvim_buf_get_lines(0, 0, -1, false) == 1, "Join arguments")
vim.bo.modified = false

vim.cmd.enew()
-- Load the ftplugins directly: isolated config tests do not install parsers.
vim.cmd("noautocmd setlocal filetype=python")
vim.cmd("runtime! ftplugin/python.vim ftplugin/python.lua")
for _, mode in ipairs({ "n", "x", "o" }) do
  for _, lhs in ipairs({ "]m", "[m", "]M", "[M", "]]", "[[", "][", "[]" }) do
    local mapping = vim.fn.maparg(lhs, mode, false, true)
    assert(mapping.desc and mapping.desc:find("function/class", 1, true), "Describe Python motion " .. lhs)
    assert(mapping.buffer == 1 and mapping.rhs:find("Python_jump", 1, true), "Preserve native Python motion")
  end
end
vim.api.nvim_buf_set_lines(0, 0, -1, false, { "def first():", "    pass", "", "def second():", "    pass" })
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.api.nvim_feedkeys("]m", "xt", false)
assert(vim.api.nvim_win_get_cursor(0)[1] == 4, "Python motion still executes native script")
vim.bo.modified = false
-- Explicit filetype change runs native undo_ftplugin and removes local motions.
vim.bo.filetype = "text"
assert(vim.fn.maparg("]m", "n", false, true).buffer ~= 1, "Clean up Python motions on filetype change")
