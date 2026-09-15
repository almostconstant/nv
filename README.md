# nv

An independent, native-first Neovim configuration for Linux and macOS.
Start from scratch; leave the existing lightweight `nvim` configuration untouched.
The `nv` launcher sets `NVIM_APPNAME=nv` to isolate configuration, data, and state.
Target Neovim 0.12; consider useful 0.13 features after release.

## Organization plan

Use Neovim's standard runtime directories and loading order, not a custom loader.
Keep configuration split from the beginning and `init.lua` small. Prefer built-in
features; add plugins only for meaningful functionality or quality-of-life gains.

Initial skeleton (planned, not yet implemented):

```text
nv/
├── README.md
├── init.lua
├── nv.nix
└── plugin/
    ├── options.lua
    ├── keymaps.lua
    └── autocmds.lua
```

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

## Loading and dependencies

- Declare plugins with native `vim.pack`, accepting its experimental status.
  Pin plugin commits and version-control the generated lockfile; do not hand-edit it.
- `vim.pack.add()` waits for installation and makes plugins available on the runtime
  path. During `init.lua`, its default defers plugin startup scripts to normal startup.
- `plugin/` files load automatically in runtime order, alphabetically within each
  runtime directory. Keep our files independent; do not also load them with `require()`.
- Use `after/plugin/` when setup needs the normal plugin startup phase to finish.
  `after/` controls loading order; it neither installs dependencies nor waits for
  asynchronous initialization. Filetype and LSP overrides follow their own loading
  phases, not a single universal "after everything" hook.
- Start with normal startup loading. No custom lazy-loading framework; consider
  targeted deferral only for measured startup cost.
- Nix owns external executables; `vim.pack` owns Neovim plugins. Decide Tree-sitter
  parser ownership before adding parsers, rather than managing them in two places.

## First implementation boundary

1. Provide a working isolated launcher without changing `nvim`.
2. Add the small, split base configuration described above.
3. Verify isolated paths and startup with a headless smoke check.

Plugin selection, language setup, parser installation, and the config deployment
mechanism remain follow-up work. Deployment must accommodate writable plugin
lockfile updates rather than assuming the configuration can live entirely in the
read-only Nix store.