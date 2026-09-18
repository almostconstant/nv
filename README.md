# nv

A native-first Neovim configuration targeting Neovim 0.12 on Linux and macOS.
Built-in functionality comes first; plugins add meaningful features and
quality-of-life improvements.

`nv` runs alongside an existing `nvim` configuration without changing it. The
launcher uses `NVIM_APPNAME=nv` to isolate configuration, data, and state. Nix
supplies Neovim and external tools; native `vim.pack` will manage plugins when added.

## Status

Editing tools, Blink completion, formatting, and language-server support are available.
Validated on Linux/aarch64 and macOS.

## Setup

Requires Nix, Bash, and a [Nerd Font](https://www.nerdfonts.com/) selected in
your terminal for fold chevrons to render correctly. The installer does not
install or configure terminal fonts.

From this checkout:

```sh
bash scripts/install.sh
nv path/to/file
```

The installer builds pinned Neovim 0.12.5, runs an isolated launcher check, links
`${XDG_CONFIG_HOME:-$HOME/.config}/nv` to this checkout, installs pinned
Tree-sitter parsers, and adds the launcher to your Nix user profile. It prints
each stage and enables verbose Nix build output;
initial evaluation and downloads can still take time. An existing link to this
checkout is accepted; any other
existing config path is refused without replacement.

It detects `profile add` versus older `profile install` and passes the
`nix-command` feature flag explicitly. No flakes, shell config changes, or global
Nix settings are required. After a successful build and smoke check, it replaces
an existing `nv` profile entry.

### Just tasks

With [Just](https://just.systems/) installed:

```sh
just               # List tasks
just check         # Check Lua and shell syntax
just test-config   # Start the full config with isolated plugin data
just test-launcher # Build and smoke-test the launcher
just test-full     # Run every check before release
just install       # Run the installer
```

Just is optional; each recipe delegates to the same commands and scripts.
Use `check` for routine configuration edits. `test-config` and `test-full`
download plugins into temporary directories, so they are slower and require
network access.

Your Nix profile's `bin` directory must be on `PATH`, normally configured by Nix's
shell initialization. If `nv` is not found, check that initialization; a common
profile path is `$HOME/.nix-profile/bin`. No manual binary copy is needed.

For checkout testing without profile installation, build with `nix-build nv.nix`
and use `./result/bin/nv` (the config symlink must already exist). The launcher
check uses temporary XDG directories and `-u NONE`, so it needs no home-directory setup.
Home Manager users can add `(import /absolute/path/to/nv/nv.nix {})` to
`home.packages` and manage the config symlink themselves rather than running the
profile installer.

Keep the checkout at its linked location. Lua changes take effect on the next
launch without rebuilding or reinstalling.

### Update or remove

After changing `nv.nix`, rerun the installer. It builds and checks the new
launcher before replacing the existing `nv` profile entry:

```sh
bash scripts/install.sh
```

The profile contains a specific store path, so `profile upgrade` cannot rebuild it
from this checkout.

To uninstall only the launcher:

```sh
nix --extra-experimental-features nix-command profile remove nv
```

Removal leaves the checkout, config symlink, and editor data intact. Home Manager
users should update or remove the package through Home Manager instead.

## Base defaults

- Space is the global leader; backslash (`\`) is the local leader.
  Mini Clue shows available keys after pausing on these and common native
  prefixes such as `g`, `z`, and `<C-w>`. Hints match Mini Files' soft background,
  muted borders, and lavender accents; standard floating windows share that
  background too.
- Mini Notify displays notifications and LSP progress with the same soft panel
  styling, retaining severity colors. `<leader>fn` opens notification history.
- Persistent undo keeps edit history across restarts in nv's isolated state
  directory. Native `u`, `<C-r>`, `:earlier`, and `:later` navigate history.
- Mini Surround adds (`sa`), deletes (`sd`), and replaces (`sr`) surroundings;
  for example, `saiw)` wraps a word in parentheses. Mini Move uses
  `Alt-h/j/k/l` to move the current line or visual selection (terminal must send
  Alt as Meta). Mini Splitjoin uses `gS` to toggle arguments between one line
  and multiple lines.
- Mini Align uses `ga` to align and `gA` to align with preview. Select lines,
  type `gA=`, then Enter to accept alignment around `=`; Escape cancels preview.
  Normal-mode `ga` replaces native character-code display (`:ascii` remains).
- Line numbers, a column-80 guide, visible whitespace, and matching-delimiter
  feedback; case-insensitive search unless the pattern contains uppercase.
- Bundled Catppuccin uses Latte with a light background and Mocha with a dark
  background.
- New splits open below or to the right. Indentation uses tabs displayed at four
  columns by default; bundled filetype rules keep formats such as Python,
  Markdown, and YAML on their recommended space-based settings.
- Mouse support is enabled in all modes and at hit-enter or more prompts.
- A transparent statusline uses soft mode-colored text and shows Git state,
  diagnostics, relative filename, filetype, line/total lines, column, percentage,
  and search count. `REC @q` appears beside the mode while recording a macro.
  The right side shows encoding (falling back to Neovim's encoding when unset),
  then the bracketed filetype icon and name, both on a transparent background.
  Indentation sits in a muted box, followed by a lavender cursor-position box. Indentation shows
  `␣` with effective space indentation width or `⇥` with tab display width, using
  current buffer settings. The command-line row stays
  visible. The tabline shows Neovim tabpages, not individual buffers, and stays
  hidden with only one tab. Clickable labels show the focused window's filetype
  icon, filename, and `+` when modified. It uses muted inactive tabs, a lavender
  active tab, and transparent empty space. Icons come from Mini Icons.
- Line wrapping is enabled for plain text and Markdown reading mode, but off
  in Markdown source mode; `:ToggleWrap` or local `\w` toggles it in the current window. Uncounted `j` and `k` follow wrapped
  screen lines.
- Visual indentation keeps its selection; `<leader>y` yanks it and
  `<leader>yy` yanks the current line to the system clipboard without changing
  normal yank behavior.
- `<leader>e` opens Mini Files beside the current file (working directory for
  unnamed buffers), with a soft background, muted borders, and lavender focused
  title. Hidden files start visible (`g.` toggles); preview starts
  off (`gp` toggles). Toggle choices persist while Neovim runs. In explorer
  normal mode, `<C-n>`/`<C-p>` select next/previous entry and `<C-y>` enters a
  directory or opens a file and closes the explorer. Insert-mode completion is
  unchanged. `gx` opens the selected file or directory in the OS default app,
  on the machine running Neovim (Linux needs an opener such as `xdg-open`).
  Use `h`/`l` to navigate, `L` to open a file and close the explorer,
  `q` to close, and `g?` for help. Edit entries to rename,
  create, or remove files; `=` previews pending operations for confirmation.
  Removed files go to Mini Files' trash under Neovim's data directory instead
  of being permanently deleted. Mini Files is also the default for local
  directory opens (`:edit .` or `nv .`). Netrw remains loaded for remote URLs,
  such as `:edit scp://user@host//absolute/path/file`, and its `:Explore` command
  remains available.
- Git signs mark added, changed, deleted, and untracked lines. `]h` and `[h`
  move to the next and previous hunk; `<leader>gp` previews the current hunk,
  `<leader>gd` diffs the current file, and `<leader>gq` lists repository hunks
  in quickfix. Mini Git provides `:Git` for repository-aware Git commands such
  as `:Git status`, `:Git log --oneline`, and `:Git commit`.
- Mini Pick finds files (`<leader>ff`), text (`<leader>fg`), buffers (`<leader>fb`),
  help (`<leader>fh`), references (`<leader>fr`), document or workspace symbols
  (`<leader>fs` / `<leader>fS`), diagnostics (`<leader>fd`), and keymaps
  (`<leader>fk`). Picker windows match Mini Files' soft background, muted borders,
  and lavender title/prompt. Built-in Python navigation mappings have readable
  function/class descriptions in keymap search and clues.
  `<leader>f.` resumes the previous picker and query;
  `<leader>q` toggles the quickfix list.
- Markdown opens in [reading mode](#markdown-reading-mode). Local `\r` switches
  the complete reading/source experience; `gx` remains Neovim's native link opener.
- English and Norwegian Bokmål spell checking is enabled for plain text and
  off by default for Markdown; local `\s` toggles it. Neovim may offer to download the missing Bokmål
  dictionary on first use.
- Tree-sitter highlighting covers Bash, C, CSS, Dockerfile, Go, HTML,
  JavaScript/TypeScript, JSON, Lua, Markdown, Nix, Perl, Python, Rust, SQL,
  Terraform, TOML, TSX, and YAML. Nix supplies parser build tools;
  `nvim-treesitter` owns parser versions and queries. Run `:TSUpdate` after
  manually updating that plugin.
- Tree-sitter folds start open with Nerd Font chevrons in an otherwise blank
  fold column. Closed folds keep the first line's syntax highlighting.
  Native `za`, `zc`, `zo`, `zM`, and `zR` mappings control them.
  Without a Nerd Font, use `:set fillchars+=foldopen:▾,foldclose:▸`.
- Tree-sitter text objects select functions (`af` / `if`), classes (`ac` / `ic`),
  parameters (`aa` / `ia`), conditionals (`ai` / `ii`), loops (`al` / `il`),
  and comments (`a/` / `i/`) where language queries support them.
- Diagnostics display inline when a language server or other provider is active.
  ShellCheck, Hadolint, SQLFluff, and TFLint lint shell scripts, Dockerfiles, SQL,
  and Terraform on save. Select SQLFluff's dialect per project in `.sqlfluff`
  (for example, `[sqlfluff]` followed by `dialect = snowflake`).
- LSP support covers Bash, C/C++, CSS, Dockerfile, Go, HTML, JSON, Lua, Nix
  (`nixd`), Python (Basedpyright plus Ruff linting), SQL, Terraform,
  JavaScript/TypeScript, and YAML. Nix supplies each server; `nvim-lspconfig`
  supplies pinned server definitions. Rust LSP is not enabled.
- `<leader>cf` formats the current buffer through Conform, without saving it.
  Formatting on save is not enabled. Nix supplies StyLua (Lua), nixfmt (Nix),
  shfmt (shell), Ruff (Python), Taplo (TOML), and Prettier (JS/TS/JSX/TSX,
  JSON/JSONC, YAML, HTML/CSS/SCSS/Less, Markdown/MDX). SQL uses the existing
  SQLFluff with project configuration and dialect. Other filetypes fall back to
  an attached LSP formatter when available. `:ConformInfo` shows formatter
  availability and errors.
- Blink completion combines LSP, path, snippet, and buffer suggestions. It
  preselects without inserting; `<C-X><C-O>` opens the menu, `<C-N>` and `<C-P>`
  select, and `<C-Y>` accepts. `<C-Space>` opens the menu or toggles
  documentation. Signature help appears when available, while ghost text previews
  suggestions after the menu closes.
- References to the symbol under the cursor highlight after a short pause when
  the attached language server supports document highlights.
- Normal-mode Escape clears search highlighting; yanks briefly highlight text.

## Markdown reading mode

New Markdown buffers open in a centered reading window, at most **80 text
columns** wide. Long lines soft-wrap at word boundaries without changing file
contents. Narrow terminals use the available width.

| Action | Markdown-local key |
| --- | --- |
| Switch reading/source mode | `\r` |
| Open browser preview | `\p` |
| Stop browser preview | `\P` |
| Toggle wrapping manually | `\w` |
| Toggle spelling manually | `\s` |

Reading mode enables Markview and inline Kitty images. It hides line numbers,
fold/sign gutters, the column guide, whitespace markers, and spell underlines.
Headings have no background; bullets use `·` and checkboxes use `☐`/`☑`.
Code backgrounds fill the bounded reading area, using Markview's
wrapping-compatible `simple` style rather than content-sized boxes.

Source mode disables Markview and document images, returning to the previous
editor layout with native syntax highlighting and no wrapping. Cursor position
and edits survive toggling. Closing or leaving the reading window also selects
source mode for that buffer; `\r` reopens it. Mode preference and Markview
rendering are buffer-scoped, not independent for multiple splits of one file.
Opening another file inside reading view keeps that file in the underlying
editor window. No separate `\v` layout toggle remains.

Snacks supplies window sizing and image rendering; Nix supplies ImageMagick.
Run `:checkhealth snacks` if images do not appear. With tmux, Kitty graphics may
require `set -g allow-passthrough on`. Terminal image placement still needs a
visual check in Kitty; headless tests cannot verify pixels.

Use browser preview for wide tables, Mermaid, and math. It starts on demand,
binds to `127.0.0.1`, and serves from the document's directory. Preview trusted
documents only. No Mermaid CLI or terminal math renderer is installed.

Try [the Markdown showcase](docs/markdown-showcase.md). Configuration is split by
purpose: `after/plugin/markdown.lua` owns visual styling and plugin setup,
`after/ftplugin/markdown.lua` owns source defaults and local keys, and
`lua/nv/markdown.lua` coordinates reading-window and image lifecycle.

## Documentation

- [Configuration organization](docs/configuration.md) — runtime directories,
  loading order, and dependency management.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for change guidelines.

## License

[MIT](LICENSE)
