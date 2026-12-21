# Realm navigation

Start `nv` with the absolute path to the Realm on the machine running Neovim.
That machine needs `monarch` on `PATH`:

```sh
MONARCH_REALM_ROOT=/path/to/your/realm nv
```

Monarch supplies the registered Province addresses. Neovim opens ordinary files.
The winbar breadcrumb (for example `sample › tools/editor › README.md`) describes
**the file**, not the tab’s working directory. Startup loads metadata in the
background without opening a navigator. Breadcrumbs and command completion read
the cache. Without a selected Realm, startup is quiet and doesn’t run Monarch.

## Open a map

| Command | File to open |
| --- | --- |
| `:Realm` | The current Province’s `MAP.md`, or the Realm’s if there’s no matching Province |
| `:Realm /` | The selected Realm’s `MAP.md` |
| `:Realm tools/editor` or `:Realm /tools/editor` | `MAP.md` at that exact registered Province root, not in its checkout |
| `:vertical Realm tools/editor` | The Province map in a vertical split |
| `:horizontal Realm /` | The Realm map in a horizontal split |
| `:tab Realm` | The contextual map in a new tab |

Use the full address, not a path or a partial match. The complete words `root`,
`province`, `provinces` and `tcd` retain their commands below. For a Province
named `root`, use `:Realm /root`.

Bare `:Realm` looks at the focused Mini Files directory first, then the named
normal file (even before its first write). Only without either does it use the
effective cwd: buffer, window, tab, then global. A file outside every Province
selects the Realm even if the cwd is in a Province. A path error stops the jump.

Plain `:Realm` uses `:edit`; the modifiers above use native split placement.
Navigation doesn’t set cwd, replace quickfix, save edits or force a buffer
switch. In Mini Files, declining to close cancels the jump. Realm never
synchronizes explorer edits for you. Wait for the jump before switching windows
or changing focus: a pending request can be discarded if its context changes.

### Choose another landing file

There’s one setting, `g:realm_landing_file` (default `MAP.md`). For example,
put this in `init.lua`, or run `:let g:realm_landing_file = 'notes/start.md'`:

```lua
vim.g.realm_landing_file = "notes/start.md"
```

The same relative name applies under **both** roots. Empty names, absolute
paths and `..` components aren’t allowed. The file must already be readable,
regular and resolve inside the requested root. A missing or invalid Province
file doesn’t open the Realm map instead, create a file or change the layout.
Use `:unlet g:realm_landing_file` to restore the default. This setting doesn’t
change directory browsing or marked README export.

## Change just this tab’s working directory

Run `:Realm tcd` from a file in a Province. Inside a Git checkout it uses the
nearest worktree root in that Province: `nv/worktrees/main/init.lua` selects
`nv/worktrees/main/`. Outside a checkout it uses the Province root:
`afk/README.md` selects `afk/`. A regular file directly under the selected Realm
root, such as top-level `AGENTS.md` or `MAP.md`, selects the Realm root instead.
`:Realm tcd root` selects the Realm root even without a file. Neither command
needs a navigator or abandons your edits.

With cached metadata the change is immediate. If metadata is loading, wait for
the ready notification and retry; there’s no delayed directory change. Compare
`:echo getcwd(-1, 0)` (tab) with `:verbose pwd` (effective cwd). A buffer-local
`:bcd` can still override the tab. `:!pwd`, `Space e` and a new `:terminal` use
the effective cwd; other tabs and running shells stay where they are. Native
`:tcd %:p:h` selects the file’s folder; `:tcd -` goes back.

## Browse directories and export READMEs

- `:Realm root` browses the Realm root in Mini Files. `:Realm province` browses
  the Province containing the focused directory or current file. Use
  `:Realm province tools/editor` to browse that Province directly.
- `Space fp` (`:Realm provinces`) opens Mini Pick. Type part of an address;
  `Tab` toggles its metadata preview. `Enter` opens the **directory** in Mini
  Files; `Esc` cancels. Browsing alone doesn’t change cwd.
- In Mini Files, `Backspace` returns to the starting directory. Press `\c`
  (`:Realm tcd`) to adopt the **focused column’s directory**, then `q` to
  return to your buffer. `Space ff` finds files and `Space fg` searches text.
- In the picker, mark Provinces with `Ctrl-X`, then press `Alt-Enter` to put
  readable Province-root `README.md` files in quickfix. `:cnext` reads the next
  one; `:colder` restores the previous list.

Warnings and errors also go to `nv-realm.log` under `:echo stdpath('log')`.

## Standalone trial (no Mini)

On stable Neovim 0.13.x, copy only `plugin/realm.lua` and `lua/realm/` under a
runtimepath entry, preserving those paths. Normal plugin loading registers
`:Realm` and its autocmds; there’s no `setup()` call. `require("realm").path()`
returns the breadcrumb. The winbar format, mappings and Mini configuration stay
in nv. Only directory browsing needs Mini Files; the picker and marked export
need Mini Pick, and opening a picker selection also needs Mini Files.

From the **integrated** checkout, run:

```sh
just test-full
./result/bin/nv --version
git diff --check
```

The full suite runs `tests/realm.lua` with Mini and the standalone smoke without
Mini. To run just the smoke, use `just test-realm` or pass an existing editor to
`bash tests/realm-smoke.sh /absolute/path/to/nvim`. The script copies the portable
files to a disposable runtimepath and starts twice with synthetic Monarch responses.
Expect `unselected` and `selected` passes covering startup, cached breadcrumbs and
completion, `tcd`, map jumps, a single setting redirecting both roots, and useful
errors for unavailable Mini actions. No real Realm needed.

## Interactive trial in nv

Use a configured nv with the pinned plugins available and a real Realm. Choose a
registered multi-segment Province with a linked worktree, readable Realm and
Province maps and a Province-root README. Substitute its address, worktree and
an existing source file below. From the integrated checkout, use a temporary
config so the launcher reads this checkout rather than the installed config:

```sh
(
  set -eu
  export MONARCH_REALM_ROOT=/absolute/path/to/realm
  export P="$MONARCH_REALM_ROOT/provinces/tools/editor"
  test -f "$P/worktrees/main/.git"
  cfg=$(mktemp -d)
  trap 'rm -rf "$cfg"' EXIT
  mkdir "$cfg/nv"
  cp nvim-pack-lock.json "$cfg/nv/"
  for entry in init.lua plugin lua after; do ln -s "$PWD/$entry" "$cfg/nv/"; done
  XDG_CONFIG_HOME="$cfg" ./result/bin/nv "$P/worktrees/main/src/main.lua"
)
```

1. Run `:tcd $MONARCH_REALM_ROOT`. Check the winbar still shows the full
   Province address. Run `:put ='trial only'`, then `:set nohidden` and `:Realm`.
   Expect native refusal to abandon the edit. Run `:set hidden`.
2. From that source, try `:vertical Realm`, `:horizontal Realm /` and
   `:tab Realm /tools/editor` in turn. Use `:echo expand('%:p')` to check the
   Province, Realm and Province maps respectively. `:close` each split or
   `:tabclose` the new tab before the next test. In the **originating tab**,
   check `:echo getcwd(-1, 0)` still shows the Realm root and the edit remains.
   Now `:Realm` should edit the Province map in place. `:buffer #` returns to
   the modified source.
3. Run `:Realm root` from the source. In the root column, add a temporary line
   with `o`, type a unique name and press `Esc`. Run `:Realm` and **decline**
   closing with pending changes. Expect the explorer and edit to remain, with
   nothing written. Undo the line with `u` (never synchronize), then `:Realm`
   should close the explorer and open the Realm map, not the source’s Province.
   Check the source still shows `+` in `:ls`.
4. Run `:enew`, then `:bcd $P`. Verify `:echo getcwd() getcwd(-1, 0)` shows the
   Province and Realm respectively. `:Realm` should open the Province map from
   the unnamed buffer. Recheck the tab cwd separately after the buffer switch.
5. Choose a name known absent under `$P`. For example, run
   `:let g:realm_landing_file = 'trial-absent.md'`, then `:vertical Realm tools/editor`.
   Expect feedback, no split or fallback and `:echo getftype($P . '/trial-absent.md') ==# ''` true.
   Keep the override. In `Space fp`, mark that Province with `Ctrl-X` and press
   `Alt-Enter`. Verify `:clist` points to its root `README.md`, not a map,
   worktree README or the override. Quit the disposable session with `:qa!`.
