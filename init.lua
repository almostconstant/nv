vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

vim.pack.add({
  { src = "https://github.com/neovim/nvim-lspconfig", version = "v2.13.0" },
  { src = "https://github.com/Saghen/blink.cmp", version = "v1.10.2" },
  { src = "https://github.com/stevearc/conform.nvim", version = "v9.1.0" },
  { src = "https://github.com/echasnovski/mini.nvim", version = "v0.18.0" },
  { src = "https://github.com/lewis6991/gitsigns.nvim", version = "v2.1.0" },
  { src = "https://github.com/mfussenegger/nvim-lint" },
  { src = "https://github.com/nvim-treesitter/nvim-treesitter" },
  { src = "https://github.com/nvim-treesitter/nvim-treesitter-context", version = "v1.0.0" },
  { src = "https://github.com/nvim-treesitter/nvim-treesitter-textobjects" },
  { src = "https://github.com/OXY2DEV/markview.nvim", version = "v29.0.0" },
  { src = "https://github.com/folke/snacks.nvim", version = "v2.32.0" },
  { src = "https://github.com/brianhuster/live-preview.nvim", version = "v0.9.7" },
})

vim.g.netrw_banner = 0
vim.g.netrw_browse_split = 0
vim.g.netrw_liststyle = 3
