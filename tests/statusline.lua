local function hl(name)
  return vim.api.nvim_get_hl(0, { name = name, link = false })
end

vim.api.nvim_buf_set_name(0, vim.fn.getcwd() .. "/lua/nv/tabline.lua")
local bar = vim.api.nvim_eval_statusline(vim.o.winbar, { winid = 0, maxwidth = 240 })
assert(bar.str:find("lua › nv › tabline.lua", 1, true), "Render path separators as breadcrumbs")
assert(vim.o.statusline == vim.api.nvim_get_option_info2("statusline", {}).default, "Use native statusline")

for _, background in ipairs({ "light", "dark" }) do
  vim.o.background = background
  local surface = hl("NormalFloat").bg
  assert(surface == (background == "light" and 0xe6e9ef or 0x313244), "Follow the background")
  for _, group in ipairs({ "MiniFilesNormal", "MiniPickNormal", "MiniClueNextKey" }) do
    assert(hl(group).bg == surface, group .. " matches native floats")
  end
  assert(not hl("StatusLine").bg and not hl("WinBar").bg, "Transparent bars")
  local tab = hl("TabLineSel")
  assert(tab.fg and tab.bg and tab.fg ~= tab.bg, "Distinct selected tab")
  vim.cmd.colorscheme("default")
  assert(hl("StatusLine").bg and hl("NormalFloat").bg ~= surface, "Do not style other themes")
  vim.cmd.colorscheme("catppuccin")
  assert(hl("NormalFloat").bg == surface, "Restore float styling on reload")
end
