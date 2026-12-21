# Changelog

## Unreleased

## 2026-12-21

### Added

- Open the current Province or Realm map with `:Realm`, the Realm map with
  `:Realm /`, or a Province map with `:Realm tools/editor`. Use `:vertical`,
  `:horizontal` or `:tab` for placement. `g:realm_landing_file` changes the
  default `MAP.md` for both roots without changing marked README export.
- [Realm navigation](docs/realm-navigation.md) can run as a standalone Neovim
  0.13.x plugin. Opening maps, breadcrumbs and `:Realm tcd` work without Mini.
- `Ctrl-Option-9` jumps to a tag like `Ctrl-]` in Normal and Visual modes.

### Changed

- Stacked splits have shaded native statuslines with lavender and teal accents,
  and side-by-side splits have a thicker vertical divider.

### Fixed

- Marksman now follows cross-file Markdown links in linked worktrees of this repository.
- The installer can update Nix profiles that already contain flake-based entries.

## 2026-12-17

### Changed

- Native floating windows now share Catppuccin borders and titles with Mini.
  Switching colorschemes no longer leaves Catppuccin styling on floats and bars.

### Removed

- Removed `:Remote`, `:RemoteCancel`, `:RemoteLog`, and the example systemd
  unit. nv no longer reads `nv-remotes.json`. Existing services and presets
  are left in place.

## 2026-12-16

### Added

- Press `-` to browse the current file's parent directory. `:edit .` and
  `nv .` open the working directory in Neovim's native directory browser.
  `<leader>e` still opens Mini Files.
- Use `:Image path/to/file.png` to display a local PNG up to 4 MiB in a
  terminal with Kitty graphics support. Run `:Image` without a path to clear it.

### Changed

- Reduced the plugin list from 12 to 2: `mini.nvim` and `nvim-lspconfig`.
  Nix now supplies all 21 Tree-sitter parsers and their queries. Rebuild the
  launcher to update them instead of running `:TSUpdate`.
- Switched to Neovim's experimental UI2 for messages and the command line,
  and to the native statusline. Use `:messages` instead of `<leader>fn`.
- Replaced Blink with native LSP completion. Use `<C-x><C-o>` for manual
  completion and `<C-x><C-f>` for filenames.
- Replaced Gitsigns with Mini Diff and Mini Git. `<leader>gp` toggles an inline
  overlay. `<leader>gq` lists hunks in enabled buffers, not the whole repository.
- `<leader>cf` now requires an attached language server that supports formatting.

### Removed

- Standalone formatting through Conform and linting on save through nvim-lint.
  Language-server diagnostics remain available.
- Sticky Tree-sitter context and named syntax text objects. Use Visual `an`
  and `in` to select syntax nodes.
- Markdown rendering, inline images, Zen mode, and browser preview. Markdown
  source still supports wrapping, spelling, and checkbox toggling.
- Netrw's `:Explore` and `scp://` editing. `:Remote` is unchanged.
