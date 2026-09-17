require("gitsigns").setup()

vim.keymap.set("n", "]h", "<Cmd>Gitsigns nav_hunk next<CR>", { desc = "Next Git hunk" })
vim.keymap.set("n", "[h", "<Cmd>Gitsigns nav_hunk prev<CR>", { desc = "Previous Git hunk" })
