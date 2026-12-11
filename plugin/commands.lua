local function toggle_wrap()
  local enabled = not vim.wo.wrap
  vim.wo.wrap = enabled
  vim.wo.linebreak = enabled
  vim.wo.breakindent = enabled
end

vim.api.nvim_create_user_command("ToggleWrap", toggle_wrap, { desc = "Toggle readable line wrapping" })

local shells = { "scratch", "companion" }
vim.api.nvim_create_user_command("Shell", function(opts)
  if not vim.list_contains(shells, opts.args) then
    return vim.notify("Use :Shell scratch or :Shell companion", vim.log.levels.WARN)
  end
  require("nv.terminal")[opts.args]()
end, {
  nargs = "?",
  desc = "Open a scratch shell or return to this tab’s companion",
  complete = function(lead)
    return vim.tbl_filter(function(name) return vim.startswith(name, lead) end, shells)
  end,
})
