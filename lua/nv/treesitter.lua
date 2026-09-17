---Tree-sitter parser and filetype inventory shared by setup and installation.
---@class NvTreesitterConfig
---@field parsers string[]
---@field filetypes string[]

---@type NvTreesitterConfig
local config = {
  parsers = {
    "bash",
    "c",
    "css",
    "dockerfile",
    "go",
    "html",
    "javascript",
    "json",
    "lua",
    "markdown",
    "markdown_inline",
    "nix",
    "perl",
    "python",
    "rust",
    "sql",
    "terraform",
    "toml",
    "tsx",
    "typescript",
    "yaml",
  },
  filetypes = {
    "c",
    "css",
    "dockerfile",
    "go",
    "html",
    "javascript",
    "javascriptreact",
    "json",
    "jsonc",
    "lua",
    "markdown",
    "nix",
    "perl",
    "python",
    "rust",
    "sh",
    "sql",
    "terraform",
    "toml",
    "terraform-vars",
    "typescript",
    "typescriptreact",
    "yaml",
  },
}

return config
