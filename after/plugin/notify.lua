local notify = require("mini.notify")

notify.setup({ window = { winblend = 0 } })

local function soften_notifications()
  for group, target in pairs({
    MiniNotifyNormal = "MiniFilesNormal",
    MiniNotifyBorder = "MiniFilesBorder",
    MiniNotifyTitle = "MiniFilesTitleFocused",
    MiniNotifyLspProgress = "MiniFilesNormal",
  }) do
    vim.api.nvim_set_hl(0, group, { link = target })
  end
end

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("nv.notify-colors", { clear = true }),
  desc = "Match notifications to Mini Files",
  callback = soften_notifications,
})
soften_notifications()

vim.keymap.set("n", "<leader>fn", notify.show_history, { desc = "Notification history" })
