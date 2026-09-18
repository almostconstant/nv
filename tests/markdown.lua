assert(vim.fn.exists(":Markview") == 2, "Load Markview")
assert(vim.fn.exists(":LivePreview") == 2, "Load browser preview")
assert(Snacks.config.image.enabled and not Snacks.image.config.doc.enabled, "Own document image lifecycle")
assert(not Snacks.image.config.math.enabled, "Do not require a math renderer")
local preview = require("livepreview.config").config
assert(preview.address == "127.0.0.1" and preview.dynamic_root, "Document-relative local browser preview")

local spec = require("markview.spec")
assert(spec.get({ "preview", "map_gx" }, { ignore_enable = true }) == false, "Keep native gx")
for level = 1, 6 do
  local heading = spec.get({ "markdown", "headings", "heading_" .. level })
  assert(heading.sign == "", "Hide heading signs")
  assert(not vim.api.nvim_get_hl(0, { name = heading.hl, link = false }).bg, "No heading background")
end
assert(spec.get({ "markdown", "code_blocks" }).style == "simple", "Wrapping-compatible code backgrounds")
for _, marker in ipairs({ "marker_minus", "marker_plus", "marker_star" }) do
  assert(spec.get({ "markdown", "list_items", marker }).text == "·", "Quiet bullet " .. marker)
end
assert(spec.get({ "markdown_inline", "checkboxes", "unchecked" }).text == "☐", "Unchecked square")
assert(spec.get({ "markdown_inline", "checkboxes", "checked" }).text == "☑", "Checked square")

vim.cmd.enew({ bang = true })
local eventignore, columns = vim.o.eventignore, vim.o.columns
vim.opt.eventignore:append("SpellFileMissing")
vim.bo.filetype = ""
-- Source-only ftplugin test: isolated config checks do not install parsers.
vim.b.nv_markdown_source = true
vim.cmd("noautocmd setlocal filetype=markdown")
dofile(vim.fn.stdpath("config") .. "/after/ftplugin/markdown.lua")
local mode = require("nv.markdown")
local mapping = vim.fn.maparg(vim.g.maplocalleader .. "r", "n", false, true)
assert(mapping.buffer == 1 and mapping.callback == mode.toggle, "One reading/source toggle")
assert(vim.fn.maparg(vim.g.maplocalleader .. "v", "n") == "", "No obsolete reading-view toggle")
assert(vim.fn.maparg("gx", "n", false, true).buffer ~= 1, "No local gx override")
assert(not vim.wo.wrap and not vim.wo.spell, "Native source defaults")

-- Exercise real Snacks windows; replace only parser/terminal-dependent renderers.
local actions, terminal, doc, placement =
  require("markview.actions"), Snacks.image.terminal, Snacks.image.doc, Snacks.image.placement
local saved =
  { actions.attach, actions.enable, actions.disable, terminal.detect, terminal.env, doc.find_visible, placement.new }
local rendered, scan, created, closed = false, nil, 0, 0
local images = { { id = 1, type = "image", src = "test.png", pos = { 1, 0 }, range = { 1, 0, 1, 10 } } }
actions.attach = function() end
actions.enable = function()
  rendered = true
end
actions.disable = function()
  rendered = false
end
terminal.detect = function(cb)
  cb()
end
terminal.env = function()
  return { placeholders = true }
end
doc.find_visible = function(_, cb)
  scan = cb
end
placement.new = function(_, src, opts)
  created = created + 1
  return {
    img = { src = src },
    opts = opts,
    update = function() end,
    close = function()
      closed = closed + 1
    end,
  }
end

vim.o.columns = 120
local parent, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
vim.api.nvim_buf_set_lines(buf, 0, -1, false, { string.rep("long paragraph ", 20), "second line" })
vim.wo.list, vim.wo.colorcolumn = true, "80"
local layout = vim.fn.winlayout()
vim.b.nv_markdown_source = nil
mode.refresh()
local reading = vim.api.nvim_get_current_win()
assert(reading ~= parent and vim.wait(1000, function()
  return rendered
end), "Default reading mode")
assert(vim.api.nvim_win_get_width(reading) == 80 and vim.fn.getwininfo(reading)[1].textoff == 0, "80 text columns")
assert(vim.wo.wrap and vim.wo.linebreak and not vim.wo.list and vim.wo.colorcolumn == "", "Quiet wrapped view")
assert(vim.api.nvim_win_get_config(reading).col > 0, "Centered reading area")
scan(images)
assert(created == 1, "Create inline image")
vim.api.nvim_buf_set_lines(buf, 1, 2, false, { "edited line" })
vim.api.nvim_win_set_cursor(reading, { 2, 3 })
mode.toggle()
assert(vim.api.nvim_get_current_win() == parent and not rendered and closed == 1, "Restore source and clear images")
assert(vim.deep_equal(vim.fn.winlayout(), layout), "Restore split layout")
assert(vim.api.nvim_win_get_cursor(parent)[1] == 2, "Preserve cursor")
assert(vim.api.nvim_buf_get_lines(buf, 1, 2, false)[1] == "edited line", "Keep edits")
assert(vim.wo.list and vim.wo.colorcolumn == "80" and not vim.wo.wrap, "Restore source window options")
scan(images)
assert(created == 1, "Late image callback cannot recreate images in source mode")
mode.refresh()
assert(vim.api.nvim_get_current_win() == parent, "Remember source preference")

for _ = 1, 3 do
  mode.toggle()
  assert(
    vim.wait(1000, function()
      return rendered
    end),
    "Re-enable reading"
  )
  mode.toggle()
  assert(not rendered and vim.api.nvim_get_current_win() == parent, "Repeated toggle restores source")
end
vim.wait(100) -- Finish scheduled cleanup from previous toggles.
local window_groups = vim.fn.getcompletion("snacks_win_", "augroup")
mode.toggle()
assert(
  vim.wait(1000, function()
    return rendered
  end),
  "Read before external close"
)
vim.api.nvim_win_set_cursor(0, { 1, 5 })
vim.api.nvim_exec_autocmds("CursorMoved", { buffer = buf })
vim.cmd.close()
assert(
  vim.wait(1000, function()
    return vim.deep_equal(vim.fn.getcompletion("snacks_win_", "augroup"), window_groups)
  end),
  "External close cleans window autocmds"
)
assert(vim.deep_equal(vim.api.nvim_win_get_cursor(parent), { 1, 5 }), "External close preserves cursor")
mode.toggle()
mode.toggle()
vim.wait(150)
assert(not rendered, "Fast open/close cannot enable a late render")
mode.toggle()
vim.o.columns = 60
vim.api.nvim_exec_autocmds("VimResized", {})
assert(
  vim.wait(1000, function()
    return vim.api.nvim_win_get_width(0) <= 60
  end),
  "Resize to narrow terminal"
)
mode.toggle()
vim.o.columns = columns

-- A new buffer opened inside reading mode must survive in the parent window.
mode.toggle()
assert(
  vim.wait(1000, function()
    return rendered
  end),
  "Read before changing buffer"
)
local other = vim.api.nvim_create_buf(true, false)
vim.api.nvim_win_set_buf(0, other)
assert(
  vim.wait(1000, function()
    return vim.api.nvim_get_current_win() == parent
  end),
  "Leave reading for another file"
)
assert(vim.api.nvim_win_get_buf(parent) == other and not rendered, "Keep newly selected file")
vim.api.nvim_win_set_buf(parent, buf)
mode.toggle()
assert(
  vim.wait(1000, function()
    return rendered
  end),
  "Read before switching windows"
)
vim.cmd("wincmd p")
assert(
  vim.wait(1000, function()
    return not rendered
  end),
  "Leaving reading window closes it"
)

mode.toggle()
assert(
  vim.wait(1000, function()
    return rendered
  end),
  "Read before splitting"
)
vim.cmd.vsplit()
local split = vim.api.nvim_get_current_win()
assert(
  vim.wait(1000, function()
    return not rendered
  end),
  "Splitting leaves reading mode"
)
assert(vim.api.nvim_win_get_config(split).relative == "", "Keep new normal split")
assert(not vim.wo.wrap, "New source split does not inherit reading wrap")
vim.cmd.close()

mode.toggle()
assert(
  vim.wait(1000, function()
    return rendered
  end),
  "Read before changing filetype"
)
vim.bo.filetype = "text"
assert(
  vim.wait(1000, function()
    return not rendered
  end),
  "Filetype change closes reading view"
)

local wiped = vim.api.nvim_create_buf(true, false)
vim.api.nvim_win_set_buf(parent, wiped)
vim.cmd("noautocmd setlocal filetype=markdown")
mode.refresh()
assert(
  vim.wait(1000, function()
    return rendered
  end),
  "Read before wiping buffer"
)
local wiped_view = vim.api.nvim_get_current_win()
vim.cmd.bwipeout({ args = { tostring(wiped) }, bang = true })
assert(
  vim.wait(1000, function()
    return not vim.api.nvim_win_is_valid(wiped_view)
  end),
  "Wiping buffer closes reading view"
)
vim.api.nvim_win_set_buf(parent, buf)

-- Restore real dependencies before the rest of the config exits.
actions.attach, actions.enable, actions.disable = saved[1], saved[2], saved[3]
terminal.detect, terminal.env, doc.find_visible, placement.new = saved[4], saved[5], saved[6], saved[7]
vim.bo.modified = false
vim.bo.filetype = "text"
for _, key in ipairs({ "r", "p", "P" }) do
  assert(vim.fn.maparg(vim.g.maplocalleader .. key, "n") == "", "Clean up Markdown mapping " .. key)
end
vim.o.eventignore = eventignore
