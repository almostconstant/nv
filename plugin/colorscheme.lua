local function apply()
  local hl = vim.api.nvim_set_hl
  local light = vim.o.background == "light"
  local surface = light and "#e6e9ef" or "#313244"
  local lavender = light and "#7287fd" or "#b4befe"

  local muted = light and "#5c5f77" or "#a6adc8"
  hl(0, "StatusLine", { fg = light and "#4c4fa8" or lavender, bg = light and "#ccd0da" or "#45475a", bold = true })
  hl(0, "StatusLineNC", { fg = muted, bg = surface })
  hl(0, "NvStatusRuler", { fg = light and "#125d56" or "#94e2d5" })
  hl(0, "WinSeparator", { fg = light and "#7c7f93" or "#7f849c" })
  hl(0, "WinBar", { fg = "fg" })
  hl(0, "WinBarNC", { fg = muted })
  hl(0, "TabLine", { fg = "fg", bg = light and "#ccd0da" or surface })
  hl(0, "TabLineSel", { fg = "#1e1e2e", bg = lavender, bold = true })

  hl(0, "NormalFloat", { fg = "fg", bg = surface })
  hl(0, "FloatBorder", { fg = light and "#8c8fa1" or "#7f849c", bg = surface })
  hl(0, "FloatTitle", { fg = lavender, bg = surface, bold = true })
  hl(0, "NvFloatAttention", { fg = light and "#df8e1d" or "#f9e2af", bg = surface })
  hl(0, "NvFloatCursorLine", { bg = light and "#ccd0da" or "#45475a" })

  -- Mini already links its windows, borders and focused titles to native groups.
  for group, target in pairs({
    TabLineFill = "WinBar",
    MiniFilesTitle = "NormalFloat",
    MiniFilesBorderModified = "NvFloatAttention",
    MiniFilesCursorLine = "NvFloatCursorLine",
    MiniPickBorderBusy = "NvFloatAttention",
    MiniPickPrompt = "FloatTitle",
    MiniPickMatchCurrent = "NvFloatCursorLine",
    MiniPickPreviewLine = "NvFloatCursorLine",
    MiniClueDescGroup = "FloatTitle",
    MiniClueNextKey = "FloatTitle",
    MiniClueNextKeyWithPostkeys = "NvFloatAttention",
    MiniClueSeparator = "FloatBorder",
  }) do
    hl(0, group, { link = target })
  end
end

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("nv.colors", { clear = true }),
  pattern = "catppuccin",
  callback = apply,
})

vim.cmd.colorscheme("catppuccin")
