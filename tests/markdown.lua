assert(vim.fn.exists(":Markview") == 2, "Load Markview")
assert(vim.fn.exists(":LivePreview") == 2, "Load browser preview")
assert(Snacks.config.image.enabled and Snacks.image.config.doc.enabled, "Enable document images")
assert(Snacks.image.config.doc.inline, "Display images inline in Kitty")
assert(not Snacks.image.config.math.enabled, "Do not require a math renderer")
local zen = Snacks.config.zen
assert(zen.win.width == 80 and zen.toggles.dim == false, "Keep Zen narrow without cursor-scope dimming")
assert(zen.win.wo.winhighlight == "Normal:NormalFloat,NormalFloat:NormalFloat", "Keep Zen background opaque")
assert(zen.win.backdrop.win.wo.winhighlight == "Normal:NormalFloat", "Match the Zen backdrop")
local preview = require("livepreview.config").config
assert(preview.address == "127.0.0.1" and preview.dynamic_root, "Document-relative local browser preview")

local spec = require("markview.spec")
assert(spec.get({ "preview", "map_gx" }, { ignore_enable = true }) == false, "Keep native gx")
for level = 1, 6 do
  local heading = spec.get({ "markdown", "headings", "heading_" .. level })
  assert(heading.sign == "", "Hide heading signs")
  assert(not vim.api.nvim_get_hl(0, { name = heading.hl, link = false }).bg, "No heading background")
end
for level = 1, 2 do
  local heading = spec.get({ "markdown", "headings", "setext_" .. level })
  assert(heading.style == "simple" and heading.sign == "", "Quiet Setext heading " .. level)
end
assert(not spec.get({ "markdown", "horizontal_rules" }), "Keep horizontal rules source-sized")
local code_blocks = spec.get({ "markdown", "code_blocks" })
assert(code_blocks.sign == false and code_blocks.style == "simple", "Quiet wrapping-compatible code blocks")
for _, marker in ipairs({ "marker_minus", "marker_plus", "marker_star" }) do
  assert(spec.get({ "markdown", "list_items", marker }).text == "·", "Quiet bullet " .. marker)
end
assert(spec.get({ "markdown_inline", "checkboxes", "unchecked" }).text == "☐", "Unchecked square")
local checked = spec.get({ "markdown_inline", "checkboxes", "checked" })
assert(checked.text == "☑" and checked.hl == "NvMarkdownCheckboxChecked", "Quiet checked square")
local checked_color = vim.o.background == "light" and 0x7287fd or 0xb4befe
assert(vim.api.nvim_get_hl(0, { name = checked.hl, link = false }).fg == checked_color, "Catppuccin checkbox color")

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
local zen_mapping = vim.fn.maparg(vim.g.maplocalleader .. "z", "n", false, true)
assert(zen_mapping.buffer == 1 and zen_mapping.callback, "Markdown Zen mapping")
local checkbox_mapping = vim.fn.maparg(vim.g.maplocalleader .. "x", "n", false, true)
assert(checkbox_mapping.buffer == 1 and checkbox_mapping.callback, "Markdown checkbox mapping")
vim.api.nvim_set_current_line("- [ ] task")
checkbox_mapping.callback()
assert(vim.api.nvim_get_current_line() == "- [x] task", "Check Markdown task")
checkbox_mapping.callback()
assert(vim.api.nvim_get_current_line() == "- [ ] task", "Uncheck Markdown task")
assert(vim.fn.maparg("gx", "n", false, true).buffer ~= 1, "Keep native gx")
assert(vim.wo.wrap and vim.wo.linebreak and vim.wo.breakindent, "Wrap Markdown in normal buffer")
assert(not vim.wo.spell, "Disable default Markdown spell underlines")
assert(vim.fn.maparg(vim.g.maplocalleader .. "v", "n") == "", "No reading-view mapping")
local columns, parent = vim.o.columns, vim.api.nvim_get_current_win()
vim.o.columns = 120
zen_mapping.callback()
local reading = vim.api.nvim_get_current_win()
assert(reading ~= parent and vim.api.nvim_win_get_config(reading).relative == "editor", "Open Zen overlay")
assert(vim.api.nvim_win_get_width(reading) == 80 and vim.wo.wrap and vim.wo.linebreak, "Use narrow wrapped Zen window")
assert(vim.wo.winhighlight:find("Normal:NormalFloat", 1, true), "Use opaque Zen background")
zen_mapping.callback()
assert(vim.api.nvim_get_current_win() == parent and not vim.api.nvim_win_is_valid(reading), "Close Zen overlay")
vim.o.columns = columns
vim.bo.modified = false
vim.bo.filetype = "text"
for _, key in ipairs({ "r", "p", "P", "x", "z" }) do
  assert(vim.fn.maparg(vim.g.maplocalleader .. key, "n") == "", "Clean up Markdown mapping " .. key)
end
vim.o.eventignore = eventignore
