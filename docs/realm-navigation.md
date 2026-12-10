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
| `:Realm root` | Edit the selected realm's `MAP.md`. |
| `:Realm province tools/editor` | Edit that province's `MAP.md`; native command-line completion offers addresses. |
| `:Realm provinces` | Open Mini Pick with province addresses and real map paths. |

The picker retains Mini Pick's normal filtering, preview, marking (`<C-x>`), and
choose-marked (`<M-CR>`) behavior. Choose-marked creates a new quickfix list;
`:colder` returns to the previous list. A normal jump does not touch quickfix or
location lists or change the working directory. Escape cancels the picker.
Missing/unreadable maps are reported before choosing or exporting marked items;
no placeholder map buffers are created. Unknown addresses, CLI failures, invalid
JSON, and an unavailable/unselected realm produce visible errors.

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
synthetic files, mocked Monarch JSON/process failures, and the installed Mini Pick
default choose/marked handlers. The test runner unsets the real realm selection.
No tracked fixtures contain real realm locations, identifiers, or notes.

The headless checks do not replace the coordinator's 0.13 runtime trial: verify
inactive-window breadcrumbs, native completion UI, picker cancel/mark/preview,
quickfix navigation, and startup error presentation interactively. This experiment
adds no automatic chdir, remote support, worktree picker, dependencies, global
keybindings, or packaging changes. Metadata changes are not watched continuously.
