# Realm navigation

`nv` shows where the current file belongs, for example `sample › tools/editor › README.md`.
That breadcrumb describes the file, not the tab’s working directory.

Start `nv` with the absolute path to your realm on the machine running Neovim.
The `monarch` command must be on that machine’s `PATH`:

```sh
MONARCH_REALM_ROOT=/path/to/your/realm nv
```

## Work in the current file’s checkout or province

Run `:Realm tcd` from a file in a province. Inside a Git checkout it uses the
nearest worktree root in that province: `nv/worktrees/main/lua/nv/realm.lua`
selects `nv/worktrees/main/`. Outside a checkout it uses the province root:
`afk/README.md` selects `afk/`. No file navigator is needed.

Try `:!pwd`, `Space e`, or a new `:terminal`. They use the effective cwd; other
tabs and running shells stay where they are. For a different directory, use
native `:tcd {path}`, or `:tcd %:p:h` for the file’s folder. `:tcd -` goes back.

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

## Open a shell in Rex

- `:Realm terminal scratch` (`Space ts`) opens a fresh shell beside the editor.
  Type `exit` to close it. Switching focus back to the editor does not close it.
- `:Realm terminal companion` (`Space tt`) opens one shell for this editor tab.
  Run it again to return to the same shell, even after another `:Realm tcd`. It
  won’t change the shell’s directory or interrupt a running command.

Both start in the tab’s chosen cwd (the effective cwd if no tab cwd is set).
To start the companion over, exit it and run the command again; the replacement
uses the tab’s cwd at that moment. Closing the editor tab forgets the pairing
without killing the shell.

## Shortcuts

- `:Realm tcd root` sets this tab’s working directory to the selected realm root without opening a navigator. `:Realm root` just browses it.
- `:Realm province` opens the province containing the current file, or the focused directory if Mini Files is open.
- `:Realm province tools/editor` opens that full province address directly.
- In `Space fp`, mark provinces with `Ctrl-X`, then press `Alt-Enter` to put their readable province-root `README.md` files in quickfix. `:cnext` reads the next one; `:colder` restores the previous list.

If `:Realm tcd` or `\c` says metadata is loading, wait for the ready notification and retry.
Warnings and errors also go to `nv-realm.log` in the directory shown by `:echo stdpath('log')`.
