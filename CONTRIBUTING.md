# Contributing

- Follow the [configuration conventions](docs/configuration.md).
- Keep changes focused.
- Run available checks and report which platforms you tested.
- Update documentation for user-facing changes.

## Lua and Neovim conventions

- Prefer Lua APIs such as `vim.opt`, `vim.opt_local`, `vim.keymap.set`, and
  `vim.api.nvim_create_autocmd()` over embedded Vimscript when equivalent.
- Use `local` scope; avoid globals except intentional Neovim or plugin settings.
- Keep filetype options and mappings buffer-local. Maintain `b:undo_ftplugin`
  when needed to clean up on filetype changes, preserving existing cleanup commands.
- Give mappings meaningful `desc` values. Preserve native mappings unless their
  replacement is deliberate.
- Do not hide required dependency failures behind silent `pcall(require, ...)`.

## Autocmds and augroups

Use one named augroup per feature, owned by one file. Prefix names with `nv.`
and clear the group when defining it so reloading that file does not duplicate
handlers:

```lua
-- plugin/yank.lua
local group = vim.api.nvim_create_augroup("nv.yank", { clear = true })

vim.api.nvim_create_autocmd("TextYankPost", {
  group = group,
  desc = "Highlight yanked text",
  callback = function()
    vim.hl.on_yank()
  end,
})
```

- Keep related autocmds in the same group and file. Always supply `group` and a
  meaningful `desc`.
- Prefer Lua `callback` functions. Use the callback's event argument, such as
  `ev.buf`, when targeting the event buffer rather than assuming it is current.
- Never clear shared groups or groups owned by plugins.
- Use `{ clear = true }` at feature setup, not inside repeating callbacks or
  per-buffer setup that would remove another buffer's handlers.
- Prefer `after/ftplugin/<type>.lua` for filetype settings instead of `FileType`
  autocmds when runtime loading already handles the work.
- Small general features can share `plugin/autocmds.lua`, each with its own
  group. Split files when a feature grows.
