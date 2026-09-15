# nv

A native-first Neovim configuration targeting Neovim 0.12 on Linux and macOS.
Built-in functionality comes first; plugins add meaningful features and
quality-of-life improvements.

`nv` is designed to run alongside an existing `nvim` configuration without
changing it. The launcher will use `NVIM_APPNAME=nv` to isolate configuration,
data, and state. Nix supplies Neovim and external tools; native `vim.pack`
manages plugins.

## Status

Early development: configuration conventions are documented; the configuration
and launcher are not implemented yet. Installation instructions will follow
once setup is available.

## Documentation

- [Configuration organization](docs/configuration.md) — runtime directories,
  loading order, and dependency management.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for change guidelines.

## License

[MIT](LICENSE)
