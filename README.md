# nv

A native-first Neovim configuration targeting Neovim 0.12 on Linux and macOS.
Built-in functionality comes first; plugins add meaningful features and
quality-of-life improvements.

`nv` runs alongside an existing `nvim` configuration without changing it. The
launcher uses `NVIM_APPNAME=nv` to isolate configuration, data, and state. Nix
supplies Neovim and external tools; native `vim.pack` will manage plugins when added.

## Status

Base configuration and launcher are available. No external plugins or language
servers yet. Tested on Linux/aarch64; macOS runtime testing is still pending.

## Setup

Requires Nix. From this checkout, build the launcher with pinned Neovim 0.12.5:

```sh
nix-build nv.nix
bash tests/smoke.sh
```

Link the checkout into Neovim's config location. This keeps configuration editable
and future plugin lockfile updates writable. The following refuses an existing
`nv` path; inspect that path yourself rather than overwriting it:

```sh
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
if [ -e "$config_home/nv" ] || [ -L "$config_home/nv" ]; then
  printf '%s\n' "Config path already exists: $config_home/nv" >&2
else
  mkdir -p "$config_home"
  ln -s "$PWD" "$config_home/nv"
fi
```

Once the link points to this checkout, run:

```sh
./result/bin/nv
```

Optionally add the launcher to the current shell's path:

```sh
export PATH="$PWD/result/bin:$PATH"
nv path/to/file
```

Keep the checkout at its linked location. Rebuild after changing `nv.nix`; Lua
changes take effect on the next launch without rebuilding.

## Base defaults

- Space is the global and local leader.
- Line numbers; case-insensitive search unless the pattern contains uppercase.
- New splits open below or to the right.
- Normal-mode Escape clears search highlighting; yanks briefly highlight text.

## Documentation

- [Configuration organization](docs/configuration.md) — runtime directories,
  loading order, and dependency management.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for change guidelines.

## License

[MIT](LICENSE)
