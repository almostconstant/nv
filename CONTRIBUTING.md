# Contributing

- Follow the [configuration conventions](docs/configuration.md).
- Keep changes focused.
- Run available checks and report which platforms you tested.
- Update documentation for user-facing changes.

## Checks

Match the check to the change:

| Change | Command |
| --- | --- |
| Documentation, options, mappings, or filetype settings | `just check` |
| Plugin setup or integration | `just test-config` |
| `nv.nix` or launcher behavior | `just test-launcher` |
| Release | `just test-full` |

`check` only validates Lua and shell syntax; it does not build or load plugins.
`test-config` starts the full config in temporary XDG directories and may download
plugins. `test-launcher` builds the package, then verifies the launcher with an
isolated filename containing spaces. Installer changes should be exercised
manually because installation modifies the user profile.

Without Just, run the corresponding scripts directly:

```sh
bash scripts/check.sh
bash tests/config.sh
nix-build nv.nix && bash tests/smoke.sh
```

For formatter/tool packaging changes, also exercise the packaged executables:

```sh
nix-build nv.nix
NV_TEST_FORMATTERS=1 bash tests/config.sh ./result/bin/nv
```

This checks formatter availability and formats Nix and JSON through Conform.
The regular full-config check covers editing modules, Nix LSP enablement, and
undo history reloaded from disk without requiring the extra tools on `PATH`.

The default config suite must not require installed non-bundled Tree-sitter
parsers. Use synthetic buffers with `noautocmd setlocal filetype=...` when
loading a filetype only for mapping/option checks. `tests/native.lua` covers native
all-lines/current-line objects and real loop selection using bundled Lua;
`tests/runtime.lua` checks yank and LSP callbacks; `tests/realm.lua` covers tab
cwd adoption beneath a buffer-local `:bcd`. `tests/tasks.lua` uses real `just`
(included in the packaged launcher) and substitutes only the Rex/Kitty launch.

Audit new native defaults against config mappings at every runtime upgrade; see
the [0.13 conflicts](docs/configuration.md#native-013-key-conflicts).

For offline named remote editor checks, run `bash tests/remote.sh /path/to/nvim`
with Neovim 0.13. It loads only the remote plugin in temporary XDG directories
and uses a local fake SSH executable; it does not download plugins or contact a VM.

An alternate Neovim or launcher can be passed to the test scripts. Report
platforms actually tested; a Linux pass is not macOS verification.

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

Target stable Neovim 0.13.0 directly; do not add compatibility shims for older versions.
Before copying older configuration examples, check installed
`:help deprecated-0.13`, `:help deprecated-0.12`, `:help deprecated-0.11`, and the relevant API help.

Common migration traps (including APIs deprecated before 0.13):

| Older pattern | Use instead |
| --- | --- |
| `buffer` option in keymaps and autocmd create/get/exec/clear APIs | `buf` |
| `vim.hl.on_yank()` | `vim.hl.hl_op()` in `TextYankPost` |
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

References: [Neovim 0.13 deprecations](https://github.com/neovim/neovim/blob/v0.13.0/runtime/doc/deprecated.txt),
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
    vim.hl.hl_op()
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
