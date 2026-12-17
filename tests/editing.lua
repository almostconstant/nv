vim.cmd.enew({ bang = true })
assert(vim.fn.maparg("<Space>y", "x") == [["+y]], "Yank selection to clipboard without extra plus key")
assert(vim.fn.maparg("<Space>yy", "n") == [["+yy]], "Yank line to clipboard without extra plus key")
assert(vim.fn.maparg("<Space>cf", "n", false, true).callback == vim.lsp.buf.format, "Use LSP formatting")
assert(vim.o.undofile, "Enable persistent undo")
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

vim.bo.modified = false

vim.cmd.enew()
vim.cmd("noautocmd setlocal filetype=python")
vim.cmd("runtime! ftplugin/python.vim ftplugin/python.lua")
local motion = vim.fn.maparg("]m", "n", false, true)
assert(motion.buffer == 1 and motion.desc:find("function/class", 1, true), "Describe Python motions")
vim.api.nvim_buf_set_lines(0, 0, -1, false, { "def first():", "    pass", "", "def second():", "    pass" })
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.api.nvim_feedkeys("]m", "xt", false)
assert(vim.api.nvim_win_get_cursor(0)[1] == 4, "Python motion still executes native script")
vim.bo.modified = false
-- Explicit filetype change runs native undo_ftplugin and removes local motions.
vim.bo.filetype = "text"
assert(vim.fn.maparg("]m", "n", false, true).buffer ~= 1, "Clean up Python motions on filetype change")

-- Mini Clue must not shadow native multicursors.
local function press(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "xt", false)
end
vim.cmd.enew({ bang = true })
assert(vim.fn.maparg("Q", "n") == "", "Leave native multicursor toggle unmapped")
local function cursor_count()
  local ns = vim.api.nvim_get_namespaces()["nvim.multicursor"]
  return ns and #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) or 0
end
press("Q")
assert(cursor_count() == 1, "Q places a multicursor")
press("<C-L>")
assert(cursor_count() == 0, "CTRL-L clears multicursors")
press("gQ")
assert(cursor_count() == 1, "gQ restores multicursors through Mini Clue")
press("<C-L>")
