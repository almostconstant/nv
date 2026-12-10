# Realm navigation

`nv` shows where the current file belongs, for example `sample › tools/editor › README.md`.
That breadcrumb describes the file, not the tab’s working directory.

Start `nv` with the absolute path to your realm on the machine running Neovim.
The `monarch` command must be on that machine’s `PATH`:

```sh
MONARCH_REALM_ROOT=/path/to/your/realm nv
```

## Work in the current file’s province

From a file such as `afk/README.md`, run `:Realm tcd` to make its province root
this tab’s working directory. A file deeper in the same province selects the
same root. No file navigator is needed. Try `:!pwd`, `Space e`, or a new
`:terminal`: each starts in the effective cwd. Other tabs and running shells
stay where they are. Use `:verbose pwd` to check the scope or `:tcd -` to go back.

## Choose a directory in Mini Files

1. Press `Space fp` (`:Realm provinces`) and type part of a province address.
   `Tab` toggles a preview of its address, realm, kind, and path. `Enter` opens
   the province in Mini Files; `Esc` cancels.
2. Browse to the directory you want. `Backspace` returns to the directory where
   Mini Files opened. Browsing alone doesn’t change your working directory.
3. Press `\c` (`:Realm tcd`) to make the **focused column’s directory** the working
   directory for this tab. Press `q` to return to your buffer with your edits intact.

`Space ff` finds files and `Space fg` searches text. Use `:verbose pwd` to see
where they’ll search, or `:tcd -` to return to the previous directory.

## Shortcuts

- `:Realm root` opens the realm directory.
- `:Realm province` opens the province containing the current file, or the focused directory if Mini Files is open.
- `:Realm province tools/editor` opens that full province address directly.
- In `Space fp`, mark provinces with `Ctrl-X`, then press `Alt-Enter` to put their readable province-root `README.md` files in quickfix. `:cnext` reads the next one; `:colder` restores the previous list.

If `:Realm tcd` or `\c` says metadata is loading, wait for the ready notification and retry.
Warnings and errors also go to `nv-realm.log` in the directory shown by `:echo stdpath('log')`.
