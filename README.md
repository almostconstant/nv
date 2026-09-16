# nv

A native-first Neovim configuration targeting Neovim 0.12 on Linux and macOS.
Built-in functionality comes first; plugins add meaningful features and
quality-of-life improvements.

`nv` runs alongside an existing `nvim` configuration without changing it. The
launcher uses `NVIM_APPNAME=nv` to isolate configuration, data, and state. Nix
supplies Neovim and external tools; native `vim.pack` will manage plugins when added.

## Status

Base configuration, native completion, and language-server support are available.
Tested on Linux/aarch64; macOS runtime testing is still pending.

## Setup

Requires Nix and Bash. From this checkout:

```sh
bash scripts/install.sh
nv path/to/file
```

The installer builds pinned Neovim 0.12.5, runs the isolated smoke check, links
`${XDG_CONFIG_HOME:-$HOME/.config}/nv` to this checkout, and adds the launcher to
your Nix user profile. It prints each stage and enables verbose Nix build output;
initial evaluation and downloads can still take time. An existing link to this
checkout is accepted; any other
existing config path is refused without replacement.

It detects `profile add` versus older `profile install` and passes the
`nix-command` feature flag explicitly. No flakes, shell config changes, or global
Nix settings are required. It does not remove existing profile packages; use the
update instructions below when replacing an installed launcher.

### Just tasks

With [Just](https://just.systems/) installed:

```sh
just           # List tasks
just build     # Build the launcher
just test      # Build, then run isolated startup and installer checks
just install   # Run the installer
```

Just is optional; each recipe delegates to the same commands and scripts.

Your Nix profile's `bin` directory must be on `PATH`, normally configured by Nix's
shell initialization. If `nv` is not found, check that initialization; a common
profile path is `$HOME/.nix-profile/bin`. No manual binary copy is needed.

For checkout testing without profile installation, build with `nix-build nv.nix`
and use `./result/bin/nv` (the config symlink must already exist). The smoke check
creates a temporary config link instead and needs no home-directory setup.
Home Manager users can add `(import /absolute/path/to/nv/nv.nix {})` to
`home.packages` and manage the config symlink themselves rather than running the
profile installer.

Keep the checkout at its linked location. Lua changes take effect on the next
launch without rebuilding or reinstalling.

### Update or remove

After changing `nv.nix`, build and test before replacing the profile entry:

```sh
nix-build nv.nix
bash tests/smoke.sh
nix --extra-experimental-features nix-command profile list
nix --extra-experimental-features nix-command profile remove nv
nix --extra-experimental-features nix-command profile add "$(readlink result)"
```

Check the name in `profile list`; substitute it for `nv` if Nix assigned a different
name. This installs a specific store path, so `profile upgrade` cannot rebuild it
from this checkout. Use `profile install` in place of `profile add` on older Nix.

To uninstall only the launcher:

```sh
nix --extra-experimental-features nix-command profile remove nv
```

Removal leaves the checkout, config symlink, and editor data intact. Home Manager
users should update or remove the package through Home Manager instead.

## Base defaults

- Space is the global leader; backslash (`\`) is the local leader.
- Line numbers, a column-80 guide, visible whitespace, and matching-delimiter
  feedback; case-insensitive search unless the pattern contains uppercase.
- New splits open below or to the right.
- Mouse support is enabled in all modes and at hit-enter or more prompts.
- Line wrapping is enabled for Markdown and plain text; `:ToggleWrap` or local
  `\w` toggles it in the current window. Uncounted `j` and `k` follow wrapped
  screen lines.
- Visual indentation keeps its selection; `<leader>+y` yanks it and
  `<leader>+yy` yanks the current line to the system clipboard without changing
  normal yank behavior.
- `<leader>e` opens native netrw in tree view; selected files target the previous
  window when available.
- English and Norwegian Bokmål spell checking is enabled for Markdown and plain
  text; local `\s` toggles it. Neovim may offer to download the missing Bokmål
  dictionary on first use.
- Diagnostics display inline when a language server or other provider is active.
- LSP support covers Bash, Python (basedpyright), Go, Terraform, YAML, JSON,
  JavaScript/TypeScript, HTML, CSS, and Lua. Nix supplies each server;
  `nvim-lspconfig` supplies pinned server definitions.
- Native completion uses server trigger characters. `<C-Space>` requests
  completion manually and `<C-Y>` accepts the selected item, including snippets.
- Normal-mode Escape clears search highlighting; yanks briefly highlight text.

## Documentation

- [Configuration organization](docs/configuration.md) — runtime directories,
  loading order, and dependency management.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for change guidelines.

## License

[MIT](LICENSE)
