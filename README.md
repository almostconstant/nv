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

### Install the launcher

Once the config link points to this checkout, add the built launcher to your Nix
user profile:

```sh
nix --extra-experimental-features nix-command profile add "$(readlink result)"
nv path/to/file
```

Older Nix versions (including 2.28) use `profile install` instead of `profile add`.
On newer versions, `install` is a deprecated alias. No flakes are required.

Your Nix profile's `bin` directory must be on `PATH`, normally configured by Nix's
shell initialization. If `nv` is not found, check that initialization; a common
profile path is `$HOME/.nix-profile/bin`. No manual binary copy is needed.

To enable the modern CLI persistently, add
`extra-experimental-features = nix-command` to `~/.config/nix/nix.conf`; then the
per-command flag can be omitted. Preserve other settings already in that file.

For checkout testing without profile installation, use `./result/bin/nv`.
Home Manager users can instead add `(import /absolute/path/to/nv/nv.nix {})` to
`home.packages` and manage installation through Home Manager.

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
