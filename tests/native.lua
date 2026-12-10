-- Native 0.13 objects and Tree-sitter alternatives, using bundled Lua only.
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
press("qqi!<Esc>q")
press("<Space>Q")
assert(vim.api.nvim_get_current_line() == "!!", "Space Q replays the last recorded macro")
for _, mode in ipairs({ "x", "o" }) do
  for _, lhs in ipairs({ "al", "il" }) do
    assert(vim.fn.maparg(lhs, mode) == "", "Leave native object unmapped: " .. lhs)
  end
  assert(vim.fn.maparg("aL", mode, false, true).desc == "Around loop")
  assert(vim.fn.maparg("iL", mode, false, true).desc == "Inside loop")
end

local lines = { "before", "  one two  ", "after" }
for _, object in ipairs({ "al", "il" }) do
  for _, prefix in ipairs({ "y", "v" }) do
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    vim.api.nvim_win_set_cursor(0, { 2, 4 })
    vim.fn.setreg('"', "not selected")
    press(prefix .. object .. (prefix == "v" and "y" or ""))
    local selected = vim.fn.getreg('"'):gsub("\n$", "")
    local expected = object == "al" and table.concat(lines, "\n") or "one two"
    assert(selected == expected, "Native " .. prefix .. object .. " selects " .. object)
  end
end

-- Lua and its parser are bundled; textobject queries come from the plugin.
vim.cmd("noautocmd setlocal filetype=lua")
vim.api.nvim_buf_set_lines(0, 0, -1, false, {
  "local before = 1", "while true do", '  print("loop")', "end", "local after = 2",
})
vim.treesitter.start(0, "lua")
for _, object in ipairs({ "aL", "iL" }) do
  for _, prefix in ipairs({ "y", "v" }) do
    vim.api.nvim_win_set_cursor(0, { 3, 4 })
    vim.fn.setreg('"', "not selected")
    press(prefix .. object .. (prefix == "v" and "y" or ""))
    local selected = vim.trim(vim.fn.getreg('"'))
    local expected = object == "aL" and 'while true do\n  print("loop")\nend' or 'print("loop")'
    assert(selected == expected, "Tree-sitter " .. prefix .. object .. " selects the loop capture")
  end
end
vim.treesitter.stop()
vim.bo.modified = false
print("Native/alternative textobject checks passed")
