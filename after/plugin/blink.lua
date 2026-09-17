require("blink.cmp").setup({
  keymap = {
    preset = "default",
    ["<C-Space>"] = false,
    ["<C-x><C-o>"] = { "show" },
  },
  completion = {
    list = {
      selection = {
        preselect = true,
        auto_insert = false,
      },
    },
    documentation = {
      auto_show = true,
      auto_show_delay_ms = 500,
    },
    ghost_text = {
      enabled = true,
      show_with_menu = false,
    },
  },
  sources = {
    default = { "lsp", "path", "snippets", "buffer" },
  },
  fuzzy = {
    implementation = "prefer_rust",
  },
  signature = {
    enabled = true,
  },
})
