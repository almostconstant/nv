# Contributing

- Follow the [configuration conventions](docs/configuration.md).
- Keep changes focused.
- Run available checks and report which platforms you tested.
- Update documentation for user-facing changes.

## Checks

From the repository root:

```sh
just test
```

Before releasing or when plugin integration changes, run the slower full-config
check. It uses temporary XDG directories and may download plugins:

```sh
just test-full
```

Without Just:

```sh
nix-build nv.nix
bash tests/smoke.sh
bash tests/install.sh
# Optional full-config check:
bash tests/config.sh
```

Installer checks use temporary paths and mocked build/profile commands. They
cover build, smoke, and parser-install failures, config conflicts, an existing
correct symlink, and both Nix command names without modifying your real profile.

The headless smoke check uses temporary XDG directories and `-u NONE`; no
home-directory installation or plugin download is needed. It only checks the
launcher boundary: the built command can start with a filename containing spaces.
Neovim owns validation of editor behavior. An alternate launcher can be supplied
as `bash tests/smoke.sh /path/to/nv`.
Report platforms actually tested; a Linux pass is not macOS verification.

## Lua and Neovim conventions

- Prefer Lua APIs such as `vim.opt`, `vim.opt_local`, `vim.keymap.set`, and
  `vim.api.nvim_create_autocmd()` over embedded Vimscript when equivalent.
- Use `local` scope; avoid globals except intentional Neovim or plugin settings.
- Keep filetype options and mappings buffer-local. Maintain `b:undo_ftplugin`
  when needed to clean up on filetype changes, preserving existing cleanup commands.
- Give mappings meaningful `desc` values. Preserve native mappings unless their
  replacement is deliberate.
- Do not hide required dependency failures behind silent `pcall(require, ...)`.

## Target-version APIs

Target Neovim 0.12 directly; do not add compatibility shims for older versions.
Before copying older configuration examples, check installed
`:help deprecated-0.12`, `:help deprecated-0.11`, and the relevant API help.

Common 0.12 migration traps:

| Older pattern | Use instead |
| --- | --- |
| `buffer` option in `vim.keymap.set()` / `vim.keymap.del()` | `buf` |
| `float` option in diagnostic jump configuration | `on_jump` callback for float behavior |
| `vim.diff()` | `vim.text.diff()` |
| `vim.lsp.semantic_tokens.start()` / `stop()` | `vim.lsp.semantic_tokens.enable(true/false)` |
| `vim.lsp.codelens.refresh()` / `clear()` | `vim.lsp.codelens.enable(true/false)` |
| `vim.lsp.stop_client()` | `client:stop()` |
| `vim.lsp.set_log_level()` | `vim.lsp.log.set_level()` |

These are migration directions, not guarantees of identical signatures; consult
API help for arguments and lifecycle behavior. Even 0.11 diagnostic migration
examples use `float = true`, which is deprecated in 0.12.

Earlier changes also matter:

- Use `vim.hl`, not `vim.highlight`; `vim.uv`, not `vim.loop`.
- Use `vim.lsp.config()` and `vim.lsp.enable()`, not legacy
  `require('lspconfig').<server>.setup()`. The `nvim-lspconfig` plugin remains useful
  as a configuration provider; its old setup API is deprecated, not the plugin.
- Use colon syntax for LSP client methods, such as `client:supports_method(...)`.
- Configure diagnostic signs with `vim.diagnostic.config({ signs = ... })`, not
  `sign_define()` calls.
- Pass hover and signature-help options to their `vim.lsp.buf` functions rather
  than installing old `vim.lsp.with()` response-handler overrides.

References: [Neovim 0.12 deprecations](https://github.com/neovim/neovim/blob/v0.12.0/runtime/doc/deprecated.txt),
[LSP configuration migration](https://github.com/neovim/nvim-lspconfig#readme).

## Autocmds and augroups

Use one named augroup per feature, owned by one file. Prefix names with `nv.`
and clear the group when defining it so reloading that file does not duplicate
handlers:

```lua
-- plugin/yank.lua
local group = vim.api.nvim_create_augroup("nv.yank", { clear = true })

vim.api.nvim_create_autocmd("TextYankPost", {
  group = group,
  desc = "Highlight yanked text",
  callback = function()
    vim.hl.on_yank()
  end,
})
```

- Keep related autocmds in the same group and file. Always supply `group` and a
  meaningful `desc`.
- Prefer Lua `callback` functions. Use the callback's event argument, such as
  `ev.buf`, when targeting the event buffer rather than assuming it is current.
- Never clear shared groups or groups owned by plugins.
- Use `{ clear = true }` at feature setup, not inside repeating callbacks or
  per-buffer setup that would remove another buffer's handlers.
- Prefer `after/ftplugin/<type>.lua` for filetype settings instead of `FileType`
  autocmds when runtime loading already handles the work.
- Small general features can share `plugin/autocmds.lua`, each with its own
  group. Split files when a feature grows.
