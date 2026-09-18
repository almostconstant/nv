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
assert(spec.get({ "markdown", "code_blocks" }).style == "block", "Use content-sized code blocks")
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
assert(not vim.wo.wrap and not vim.wo.linebreak and not vim.wo.breakindent, "Disable Markdown wrapping")
assert(not vim.wo.spell, "Disable default Markdown spell underlines")
assert(vim.fn.maparg(vim.g.maplocalleader .. "v", "n") == "", "Remove reading view mapping")
vim.bo.filetype = "text"
for key in pairs(mappings) do
  assert(vim.fn.maparg(vim.g.maplocalleader .. key, "n") == "", "Clean up Markdown mapping " .. key)
end
vim.o.eventignore = eventignore
