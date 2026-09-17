local conform = require("conform")

conform.setup({
  default_format_opts = { lsp_format = "fallback", timeout_ms = 10000 },
  formatters_by_ft = {
    lua = { "stylua" },
    nix = { "nixfmt" },
    sh = { "shfmt" },
    python = { "ruff_format" },
    toml = { "taplo" },
    sql = { "sqlfluff" },
    javascript = { "prettier" },
    javascriptreact = { "prettier" },
    typescript = { "prettier" },
    typescriptreact = { "prettier" },
    json = { "prettier" },
    jsonc = { "prettier" },
    yaml = { "prettier" },
    html = { "prettier" },
    css = { "prettier" },
    scss = { "prettier" },
    less = { "prettier" },
    markdown = { "prettier" },
    mdx = { "prettier" },
  },
})

vim.keymap.set("n", "<leader>cf", function()
  conform.format()
end, { desc = "Format buffer" })
