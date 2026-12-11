# nv

A native-first Neovim configuration targeting stable Neovim 0.13.0 on Linux and macOS.
Built-in functionality comes first; plugins add meaningful features and
quality-of-life improvements.

`nv` runs alongside an existing `nvim` configuration without changing it. The
launcher uses `NVIM_APPNAME=nv` to isolate configuration, data, and state. Nix
supplies Neovim and external tools; native `vim.pack` manages plugins.

## Status

Editing tools, Blink completion, formatting, and language-server support are available.
The 0.13 migration is tested on x86_64 Linux. macOS runtime validation is pending.

## Setup

Requires Nix, Bash, and a [Nerd Font](https://www.nerdfonts.com/) selected in
your terminal for fold chevrons to render correctly. The installer does not
install or configure terminal fonts.

From this checkout:

```sh
bash scripts/install.sh
nv path/to/file
```

The installer builds pinned Neovim 0.13.0, runs an isolated launcher check, links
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

You can also run the scripts directly. The packaged `nv` includes `just` for `:Just`.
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

If the installer reports a plugin revision mismatch, open `./result/bin/nv` with
this checkout linked, run `:packupdate ++lockfile`, review the diff, and `:write`
to apply the pinned revisions. Quit and rerun the installer to update the parsers.
Fresh installs already use the lockfile.

The profile contains a specific store path, so `profile upgrade` cannot rebuild it
from this checkout.

To uninstall only the launcher:

```sh
nix --extra-experimental-features nix-command profile remove nv
```

Removal leaves the checkout, config symlink, and editor data intact. Home Manager
users should update or remove the package through Home Manager instead.

## Base defaults

- `Q` toggles a native multicursor. `Ctrl-L` clears the cursors and `gQ`
  restores them.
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
  visible. A top winbar shows the relative file path, while Tree-sitter pins
  enclosing classes and functions below it during long scrolls (`:TSContext toggle`
  toggles the pinned context). The tabline shows Neovim tabpages, not individual buffers, and stays
  hidden with only one tab. Clickable labels show the focused window's filetype
  icon, filename, and `+` when modified. It uses muted inactive tabs, a lavender
  active tab, and transparent empty space. Icons come from Mini Icons.
- Line wrapping is enabled for plain text and Markdown; `:ToggleWrap` or local
  `\w` toggles it in the current window. Uncounted `j` and `k` follow wrapped
  screen lines.
- Visual indentation keeps its selection; `<leader>y` yanks it and
  `<leader>yy` yanks the current line to the system clipboard without changing
  normal yank behavior.
- After setting a tab cwd (for example with `:Realm tcd`), `<leader>e` opens Mini
  Files in the effective working directory. Otherwise it opens beside the current
  file, or in the working directory for unnamed buffers. The explorer uses a soft
  background, muted borders, and a lavender focused title. Hidden files start visible (`g.` toggles); preview starts
  off (`gp` toggles). Toggle choices persist while Neovim runs. In explorer
  normal mode, `<C-n>`/`<C-p>` select next/previous entry and `<C-y>` enters a
  directory or opens a file and closes the explorer. Insert-mode completion is
  unchanged. `gx` opens the selected file or directory in the OS default app,
  on the machine running Neovim (Linux needs an opener such as `xdg-open`).
  Use `h`/`l` to navigate and `Backspace` to return to the starting directory.
  Within the selected realm, `\c` makes the focused directory this tab’s cwd.
  Use `L` to open a file and close the explorer, `q` to close, and `g?` for help. Edit entries to rename,
  create, or remove files; `=` previews pending operations for confirmation.
  Removed files go to Mini Files' trash under Neovim's data directory instead
  of being permanently deleted. Mini Files is also the default for local
  directory opens (`:edit .` or `nv .`). Netrw remains loaded for remote URLs,
  such as `:edit scp://user@host//absolute/path/file`, and its `:Explore` command
  remains available.
- In Rex, `Space ts` runs `:Shell scratch` (a fresh shell) and `Space tt` runs
  `:Shell companion` (one reusable shell per editor tab). Neither needs a realm.
  New shells start in the tab’s cwd if set, otherwise in the effective cwd.
  Returning to a companion leaves its cwd and process alone. To start over, type
  `exit` in it, then press `Space tt`. Closing the editor tab unpairs the shell
  without killing it.
- `:Task cargo test` runs an explicit command in a fresh Rex or local Kitty pane
  beside the editor. It keeps focus in the editor and leaves output and exit
  status in the pane. It uses the same cwd as a new shell, not the companion.
  Arguments are literal: escape a space as `\ `; pipes and globs aren't shell syntax here.
- `:Just check` runs a recipe from the justfile found by `just` in that cwd or
  its parents. `:Just` runs the default recipe. To choose another file once,
  use `:Just -f ../tools/justfile check` (or `--justfile`). Tab completes file
  paths after the flag and recipes from the selected file. Kitty requires an
  already-authorized local remote-control socket; neither command needs a realm.
- Git signs mark added, changed, deleted, and untracked lines. `]h` and `[h`
  move to the next and previous hunk; `<leader>gp` previews the current hunk,
  `<leader>gd` diffs the current file, and `<leader>gq` lists repository hunks
  in quickfix. Mini Git provides `:Git` for repository-aware Git commands such
  as `:Git status`, `:Git log --oneline`, and `:Git commit`.
- Mini Pick finds files (`<leader>ff`), text (`<leader>fg`), buffers (`<leader>fb`),
  provinces (`<leader>fp`), help (`<leader>fh`), references (`<leader>fr`), document or workspace symbols
  (`<leader>fs` / `<leader>fS`), diagnostics (`<leader>fd`), and keymaps
  (`<leader>fk`). `<leader>fF` also finds Git-ignored files while excluding
  `node_modules` and `.venv`. Picker windows match Mini Files' soft background,
  muted borders, and lavender title/prompt. Built-in Python navigation mappings have readable
  function/class descriptions in keymap search and clues.
  `<leader>f.` resumes the previous picker and query;
  `<leader>q` toggles the quickfix list.
- Markdown renders through [Markview and Snacks Image](#markdown-rendering) in
  the normal buffer. Local `\r` toggles Markview; `gx` remains Neovim's native
  link opener.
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
  parameters (`aa` / `ia`), conditionals (`ai` / `ii`), loops (`aL` / `iL`),
  and comments (`a/` / `i/`) where language queries support them. Native `al` /
  `il` select all buffer lines / the current line without surrounding whitespace;
  loop objects use capital `L`.
  See the [0.13 key conflicts](docs/configuration.md#native-013-key-conflicts).
- Diagnostics display inline when a language server or other provider is active.
  ShellCheck, Hadolint, SQLFluff, and TFLint lint shell scripts, Dockerfiles, SQL,
  and Terraform on save. Select SQLFluff's dialect per project in `.sqlfluff`
  (for example, `[sqlfluff]` followed by `dialect = snowflake`).
- LSP support covers Bash, C/C++, CSS, Dockerfile, Go, HTML, JSON, Lua, Markdown
  (Marksman), Nix (`nixd`), Python (Basedpyright plus Ruff linting), SQL,
  Terraform, JavaScript/TypeScript, and YAML. Nix supplies each server; `nvim-lspconfig`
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

## Markdown rendering

Markdown renders in the normal editor buffer and soft-wraps at word boundaries
without changing file contents.

| Action | Markdown-local key |
| --- | --- |
| Toggle Markview rendering | `\r` |
| Toggle 80-column Zen view | `\z` |
| Open browser preview | `\p` |
| Stop browser preview | `\P` |
| Toggle wrapping | `\w` |
| Toggle spelling | `\s` |
| Toggle checkbox on current line | `\x` |

Headings have no background or Markview gutter signs; Setext underlines and
horizontal rules stay source-sized. Bullets use `·`; checkboxes use muted `☐`
and muted green `☑`.
Code backgrounds use Markview's wrapping-compatible `simple` style. `\r`
toggles Markview only; Snacks document images remain active.

`\z` opens the same buffer in Snacks Zen's centered 80-column window. The whole
view uses one opaque background, hiding the underlying duplicate. Cursor-scope
dimming is disabled, so prose keeps uniform brightness. Snacks owns window
cleanup and option restoration. Markview, images, edits, and source buffer remain
shared.

Snacks renders images inline in Kitty; Nix supplies ImageMagick. Run
`:checkhealth snacks` if images do not appear. With tmux, Kitty graphics may
require `set -g allow-passthrough on`. Terminal image placement still needs a
visual check in Kitty; headless tests cannot verify pixels.

Use browser preview for wide tables, Mermaid, and math. It starts on demand,
binds to `127.0.0.1`, and serves from the document's directory. Preview trusted
documents only. No Mermaid CLI or terminal math renderer is installed.

Try [the Markdown showcase](docs/markdown-showcase.md). `after/plugin/markdown.lua`
owns plugin setup and styling; `after/ftplugin/markdown.lua` owns Markdown-local
settings and keys.

## Documentation

- [Named remote editors](docs/remote.md) — start or resume a VM-owned editor in the background with `:Remote`, cancel pending setup with `:RemoteCancel`, or diagnose a failure with `:RemoteLog`.
- [Realm navigation](docs/realm-navigation.md) — scoped winbar, directory browsing, and README quickfix export.
- [Configuration organization](docs/configuration.md) — runtime directories,
  loading order, and dependency management.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for change guidelines.

## License

[MIT](LICENSE)
