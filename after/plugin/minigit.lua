require("mini.git").setup()
require("mini.diff").setup({ view = { style = "sign" } })

vim.keymap.set("n", "<leader>gd", "<Cmd>Git diff -- %<CR>", { desc = "Diff saved file against index" })
vim.keymap.set("n", "<leader>gp", MiniDiff.toggle_overlay, { desc = "Toggle Git diff overlay" })
vim.keymap.set("n", "<leader>gq", function()
  vim.fn.setqflist(MiniDiff.export("qf"))
  vim.cmd.cwindow()
end, { desc = "List Git hunks in enabled buffers" })
