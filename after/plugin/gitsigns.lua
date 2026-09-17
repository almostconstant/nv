require("gitsigns").setup()

vim.keymap.set("n", "]h", "<Cmd>Gitsigns nav_hunk next<CR>", { desc = "Next Git hunk" })
vim.keymap.set("n", "[h", "<Cmd>Gitsigns nav_hunk prev<CR>", { desc = "Previous Git hunk" })
vim.keymap.set("n", "<leader>gd", "<Cmd>Gitsigns diffthis<CR>", { desc = "Diff current file" })
vim.keymap.set("n", "<leader>gp", "<Cmd>Gitsigns preview_hunk<CR>", { desc = "Preview Git hunk" })
vim.keymap.set("n", "<leader>gq", "<Cmd>Gitsigns setqflist all<CR>", { desc = "List repository hunks" })
