# Realm navigation

Select a local realm explicitly in the editor host's environment before starting
Neovim, for example `MONARCH_REALM_ROOT=/srv/realms/sample`. `monarch` must be on
that host's `PATH`. No realm is inferred from cwd, and no SSH connection is made.
The only CLI calls are the read-only, JSON-producing `monarch context realm`
(`data.realm.root` and `data.realm.id`) and `monarch province list`
(province address, kind, and path), with `MONARCH_REALM_ROOT` explicitly passed
to each process. Addresses such as `tools/editor` remain intact.

| Command | Action |
| --- | --- |
| `:Realm root` | Open Mini Files rooted at the selected realm directory. |
| `:Realm province` | Browse the province containing the directory focused in Mini Files, or the current file when Mini Files is closed. |
| `\c` in Mini Files or `:Realm tcd` | Make the focused Mini Files directory the working directory for this Neovim tab. |
| `:Realm province tools/editor` | Open Mini Files rooted at that province directory; native command-line completion offers addresses. |
| `Space fp` or `:Realm provinces` | List full province addresses. `Tab` toggles the highlighted province’s metadata; `Enter` browses its root in Mini Files. |

Browsing uses the existing Mini Files configuration without changing cwd or
replacing the underlying buffer. Its default `q` returns to that buffer. Browsing
works without a `README.md` or `MAP.md` and leaves quickfix and location lists alone.
The picker starts with preview off. The preview shows Address, Realm, Kind, and
Path (relative to the realm root), using the existing Monarch responses without
reading a README. Escape cancels; `<C-x>` marks provinces.

After choosing a province, browse to the directory you want, press `\c` to use
it for this tab, then `q` to close Mini Files. `Backspace` returns the explorer
to the directory where it opened without changing the tab’s working directory.
`:pwd` in the editing window shows where `Space ff` and `Space fg` will search;
`:tcd -` returns to the previous working directory. If you navigate deeper in
Mini Files before running `:Realm tcd`, it uses the directory in the focused
column, not the highlighted entry. Without an open explorer, or outside the
selected realm, it reports an error without changing cwd. Native `:tcd`
applies in the editing window; other windows with their own `:lcd` and all
other tabs keep their directories. A buffer-local `:bcd` takes precedence over
the adopted tab directory. Use `:verbose pwd` to see which scope is active,
`:bcd!` to clear the buffer override, or `:tcd!` to unset the tab directory.
Neither browsing nor `:Realm tcd` clears the buffer override.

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
its modified flag and styling.

Startup and the browse commands load metadata asynchronously. Each CLI read has a
three-second timeout and runs without a shell. Only the latest request for the
selected root can publish results. Switching to another window or buffer while
waiting does not open a picker or explorer over it. Completion reads only the
current realm’s cache; redraw never calls Monarch. A failed refresh clears stale
scope labels. Run a browse command to retry or refresh changed metadata.

`\c` uses the last validated context, rechecks the selected root and the focused
directory on disk, and sets the tab directory **before returning**. It does not
need another Monarch call. If no valid context is cached yet, it fetches one and
asks you to retry; it never changes cwd later on your behalf.

A successful browse names the realm or full province address. Changing the tab
directory reports its path, including the worktree directory if you chose one;
this is not a Git branch switch. Success messages are not written to disk.
Warnings and errors both notify and append a diagnostic to
`stdpath('log')/nv-realm.log` on the editor host. For example, a timeout names
the command that timed out. The log omits paths, addresses, CLI output and the
environment. Missing READMEs produce a warning, not a navigation failure.

## Checks and boundaries

`bash scripts/check.sh` checks syntax. `bash tests/config.sh /path/to/isolated/nvim`
runs the full configuration and focused `tests/realm.lua` checks using temporary
synthetic files, mocked Monarch JSON/process failures and unreadability, real Mini
Files open/quit, Mini Pick filtering/Enter/mark/Alt-Enter, and its default quickfix
export handler. The test runner unsets the real realm selection.
No tracked fixtures contain real realm locations, identifiers, or notes.

For interactive checks, verify inactive-window breadcrumbs, native completion,
picker cancel/mark/preview, quickfix navigation, and startup error messages.
