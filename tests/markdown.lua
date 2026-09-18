assert(vim.fn.exists(":Markview") == 2, "Load Markview")
assert(vim.fn.exists(":LivePreview") == 2, "Load browser preview")
assert(Snacks.config.image.enabled, "Enable Snacks images")
assert(Snacks.image.config.doc.inline, "Display images inline in Kitty")
assert(not Snacks.image.config.math.enabled, "Do not require a math renderer")
local preview = require("livepreview.config").config
assert(preview.address == "127.0.0.1", "Keep preview server local")
assert(preview.dynamic_root, "Resolve preview assets relative to document")

local spec = require("markview.spec")
for level = 1, 6 do
  local heading = spec.get({ "markdown", "headings", "heading_" .. level })
  assert(heading.sign == "", "Hide heading signs")
  assert(not vim.api.nvim_get_hl(0, { name = heading.hl, link = false }).bg, "No heading background")
end
assert(spec.get({ "markdown", "code_blocks" }).sign == false, "Hide code signs")
for _, marker in ipairs({ "marker_minus", "marker_plus", "marker_star" }) do
  assert(spec.get({ "markdown", "list_items", marker }).text == "·", "Quiet bullet " .. marker)
end
assert(spec.get({ "markdown_inline", "checkboxes", "unchecked" }).text == "☐", "Unchecked square")
assert(spec.get({ "markdown_inline", "checkboxes", "checked" }).text == "☑", "Checked square")

vim.cmd.enew({ bang = true })
local eventignore = vim.o.eventignore
vim.opt.eventignore:append("SpellFileMissing")
vim.bo.filetype = ""
-- Isolated config checks do not install Tree-sitter parsers.
vim.cmd("noautocmd setlocal filetype=markdown")
dofile(vim.fn.stdpath("config") .. "/after/ftplugin/markdown.lua")
local mappings = {
  r = "<Cmd>Markview toggle<CR>",
  p = "<Cmd>LivePreview start<CR>",
  P = "<Cmd>LivePreview close<CR>",
}
for key, rhs in pairs(mappings) do
  local mapping = vim.fn.maparg(vim.g.maplocalleader .. key, "n", false, true)
  assert(mapping.buffer == 1 and mapping.rhs == rhs, "Markdown mapping " .. key)
end
assert(vim.fn.maparg("gx", "n", false, true).buffer ~= 1, "Keep native gx")
local columns = vim.o.columns
vim.o.columns = 120
local original = vim.api.nvim_get_current_win()
local view = vim.fn.maparg(vim.g.maplocalleader .. "v", "n", false, true)
assert(view.buffer == 1 and view.callback, "Buffer-local reading view")
view.callback()
local reading = vim.api.nvim_get_current_win()
assert(reading ~= original and vim.api.nvim_win_get_config(reading).relative == "editor", "Open reading float")
assert(vim.api.nvim_win_get_width(reading) - require("mini.misc").get_gutter_width() == 80, "80 editable columns")
assert(vim.wo.wrap and vim.wo.linebreak, "Wrap prose in reading view")
view.callback()
assert(not vim.api.nvim_win_is_valid(reading) and vim.api.nvim_get_current_win() == original, "Restore original view")
vim.o.columns = 60
view.callback()
assert(vim.api.nvim_win_get_width(0) <= 58, "Fit narrow terminals")
view.callback()
vim.o.columns = columns
vim.bo.filetype = "text"
assert(vim.fn.maparg(vim.g.maplocalleader .. "v", "n") == "", "Clean up reading view mapping")
for key in pairs(mappings) do
  assert(vim.fn.maparg(vim.g.maplocalleader .. key, "n") == "", "Clean up Markdown mapping " .. key)
end
vim.o.eventignore = eventignore
