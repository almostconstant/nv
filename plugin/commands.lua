local function toggle_wrap()
  local enabled = not vim.wo.wrap
  vim.wo.wrap = enabled
  vim.wo.linebreak = enabled
  vim.wo.breakindent = enabled
end

vim.api.nvim_create_user_command("ToggleWrap", toggle_wrap, { desc = "Toggle readable line wrapping" })
