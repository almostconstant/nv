# Realm navigation experiment

This branch targets Neovim **0.13** for an isolated trial; the repository's 0.12
packaging is unchanged. Do not install this experiment over a home configuration.
The coordinator supplies isolated 0.13 and performs the full runtime trial.

Select a local realm explicitly in the editor host's environment before starting
Neovim, for example `MONARCH_REALM_ROOT=/srv/realms/sample`. `monarch` must be on
that host's `PATH`. No realm is inferred from cwd, and no SSH connection is made.
The only CLI calls are the read-only, JSON-producing `monarch context realm`
(`data.realm.root` and `data.realm.id`) and `monarch province list`
(`data.provinces[].address` and `.path`), with `MONARCH_REALM_ROOT` explicitly
passed to each process. Nested addresses such as `tools/editor` remain intact.

| Command | Action |
| --- | --- |
| `:Realm root` | Open Mini Files rooted at the selected realm directory. |
| `:Realm province` | Browse the province containing the directory focused in Mini Files, or the current file when Mini Files is closed. |
| `:Realm tcd` | Make the focused Mini Files directory the working directory for this Neovim tab. |
| `:Realm province tools/editor` | Open Mini Files rooted at that province directory; native command-line completion offers addresses. |
| `:Realm provinces` | Open Mini Pick with searchable province addresses and directory previews; Enter browses the selected root in Mini Files. |

Browsing uses the existing Mini Files configuration without changing cwd or
replacing the underlying buffer. Its default `q` returns to that buffer. Browsing
works without a `README.md` or `MAP.md` and leaves quickfix and location lists alone.
Escape cancels the picker; normal Mini Pick filtering, preview, and marking
(`<C-x>` to mark several provinces) remain available.

To work at a province root, run `:Realm province`, then `:Realm tcd`, then `q`.
`:pwd` in the editing window shows where `Space ff` and `Space fg` will search;
`:tcd -` returns to the previous working directory. If you navigate deeper in
Mini Files before running `:Realm tcd`, it uses the directory in the focused
column, not the highlighted entry. Without an open explorer, or outside the
selected realm, it reports an error without changing cwd. Native `:tcd`
applies in the editing window; other windows with their own `:lcd` and all
other tabs keep their directories.

Alt-Enter (`<M-CR>`) exports marked provinces to a new native quickfix list using
only readable **province-root `README.md`** files, labeled with full addresses.
It never exports `MAP.md` or a project/worktree README and never creates missing
READMEs. Missing/unreadable READMEs are omitted with a notification naming their
addresses; readable entries in a mixed selection are still exported. If none are
readable, the existing quickfix list and history remain untouched. Otherwise,
`:colder` returns to the previous list. Exports preserve cwd and location lists.
Unknown addresses, CLI failures, invalid JSON, and an unavailable/unselected realm
produce visible errors.

For ordinary file buffers inside the selected realm, the existing winbar becomes
`sample › tools/editor › relative › file.lua` (realm-only files omit the province).
Other files, unnamed buffers, and special buffers retain the normal path winbar.
Scope matching uses path boundaries and resolved existing symlinks, not a string
prefix that would include a similarly named sibling directory. The winbar retains
its modified flag and styling; no keys or settings are migrated.

Metadata is loaded once after startup when a realm is selected, then refreshed by
each `:Realm` command. Completion uses that cache. Each CLI read has a three-second
timeout and runs without a shell; it can briefly block on startup/commands, never
on redraw. Buffer events cache breadcrumbs. After metadata changes or changing
`vim.env.MONARCH_REALM_ROOT`, run a `:Realm` command to refresh. Failed refreshes
clear stale scope labels; normal editing remains available.

## Checks and boundaries

`bash scripts/check.sh` checks syntax. `bash tests/config.sh /path/to/isolated/nvim`
runs the full configuration and focused `tests/realm.lua` checks using temporary
synthetic files, mocked Monarch JSON/process failures and unreadability, real Mini
Files open/quit, Mini Pick filtering/Enter/mark/Alt-Enter, and its default quickfix
export handler. The test runner unsets the real realm selection.
No tracked fixtures contain real realm locations, identifiers, or notes.

The headless checks do not replace the coordinator's 0.13 runtime trial: verify
inactive-window breadcrumbs, native completion UI, picker cancel/mark/preview,
quickfix navigation, and startup error presentation interactively. This experiment
adds no automatic chdir, remote support, worktree picker, dependencies, global
keybindings, or packaging changes. Metadata changes are not watched continuously.
