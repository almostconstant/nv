vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

vim.pack.add({
  { src = "https://github.com/neovim/nvim-lspconfig", version = "v2.13.0" },
  { src = "https://github.com/echasnovski/mini.nvim", version = "v0.18.0" },
  { src = "https://github.com/nvim-treesitter/nvim-treesitter" },
  { src = "https://github.com/brianhuster/live-preview.nvim", version = "v0.9.7" },
})

vim.g.netrw_banner = 0
vim.g.netrw_browse_split = 0
vim.g.netrw_liststyle = 3
