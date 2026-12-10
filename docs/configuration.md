# Configuration organization

These conventions describe how `nv` configuration is organized as it is built;
not every directory or feature exists yet.

Use Neovim's standard runtime directories and loading order, not a custom loader.
Keep configuration split from the beginning and `init.lua` small. Prefer built-in
features; add plugins only for meaningful functionality or quality-of-life gains.

## Directory responsibilities

| Location | Responsibility |
| --- | --- |
| `init.lua` | Leader keys, globals plugins read during startup, and `vim.pack.add()` declarations. |
| `plugin/` | Automatically loaded, plugin-independent options, mappings, autocmds, and native feature setup. |
| `after/plugin/` | Plugin-dependent setup and mappings, plus deliberate late overrides. |
| `after/ftplugin/` | Filetype-local overrides after bundled and plugin defaults. |
| `lsp/` | Locally owned language-server definitions. |
| `after/lsp/` | Overrides of supplied language-server definitions. |
| `lua/nv/` | Reusable helpers only when needed; explicitly loaded with `require()`. |
| `nv.nix` | Neovim, the isolated `nv` launcher, and required external executables. |
| `nvim-pack-lock.json` | Generated plugin lockfile, committed to version control once plugins are added. |

Add feature-specific files and runtime directories when their first feature lands;
no empty placeholders. Keep general mappings separate from plugin-dependent
mappings, which belong with the corresponding setup in `after/plugin/`.

## Loading phases

- `init.lua` establishes pre-load settings and declares packages.
  `vim.pack.add()` waits for installation and makes plugins available on the runtime
  path. During `init.lua`, its default defers plugin startup scripts to normal startup.
- `plugin/` files load automatically in runtime order, alphabetically within each
  runtime directory. Keep our files independent; do not also load them with `require()`.
- Use `after/plugin/` when setup needs the normal plugin startup phase to finish.
  `after/` controls loading order; it neither installs dependencies nor waits for
  asynchronous initialization. Filetype and LSP overrides follow their own loading
  phases, not a single universal "after everything" hook.
- Use buffer-local settings in `after/ftplugin/`. Server definitions in `lsp/`
  still need activation with `vim.lsp.enable()`; activate supplied definitions
  after their config-provider plugin is available.
- Use normal startup loading. No custom lazy-loading framework; consider targeted
  deferral only for measured startup cost.

## Dependency management

Use native `vim.pack`, accepting its experimental status. Pin plugin commits and
version-control the generated lockfile; do not hand-edit it. Review updates before
accepting them and restart to consistently use updated plugin code.

Nix owns Neovim and external executables; `vim.pack` owns Neovim plugins.
`nv.nix` pins the [Nixpkgs update for stable Neovim 0.13.0](https://github.com/NixOS/nixpkgs/pull/599971)
by commit and content hash. Its optional `pkgs` argument must supply Neovim 0.13.x.
`nvim-treesitter` owns Tree-sitter parser artifacts and matching queries. Nix
supplies its required CLI, compiler, download, and archive tools; it does not
install competing parser builds.

The launcher sets `NVIM_APPNAME=nv` before starting Neovim, keeping standard paths
separate from `nvim`. The config directory is a symlink to the writable checkout,
not a read-only Nix-store copy. Nix builds the launcher independently of the Lua
files; see the [setup instructions](../README.md#setup).

## Native 0.13 key conflicts

Mini Clue 0.18 treats Normal-mode `Q` as a macro key. Leave it to Neovim for
multicursors; `Space Q` replays the last recorded macro and `@{register}` still
runs a specific macro.

Native `al` selects all lines in the buffer, and `il` selects the current line
without surrounding whitespace. Keep both unmapped in Visual and operator-pending
modes. Tree-sitter around/inside loop objects move to `aL` / `iL`; other existing
Tree-sitter textobjects are unchanged. `tests/native.lua` exercises native objects
and real loop selection with the bundled Lua parser and plugin queries.

## References

- [Neovim 0.13 startup and runtime loading](https://github.com/neovim/neovim/blob/v0.13.0/runtime/doc/starting.txt)
- [Native package management](https://github.com/neovim/neovim/blob/v0.13.0/runtime/doc/pack.txt)
- [LSP configuration](https://github.com/neovim/neovim/blob/v0.13.0/runtime/doc/lsp.txt)
