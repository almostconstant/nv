local files = require("mini.files")
local show_hidden, show_preview = true, false

local function filter(entry)
  return show_hidden or entry.name:sub(1, 1) ~= "."
end

files.setup({
  content = { filter = filter },
  options = { use_as_default_explorer = false, permanent_delete = false },
})

local function soften_explorer()
  local light = vim.o.background == "light"
  local bg = light and "#e6e9ef" or "#313244"
  vim.api.nvim_set_hl(0, "MiniFilesNormal", { fg = light and "#4c4f69" or "#cdd6f4", bg = bg })
  -- Mini Clue uses NormalFloat directly for its otherwise unhighlighted area.
  vim.api.nvim_set_hl(0, "NormalFloat", { link = "MiniFilesNormal" })
  vim.api.nvim_set_hl(0, "MiniFilesBorder", { fg = light and "#8c8fa1" or "#7f849c", bg = bg })
  vim.api.nvim_set_hl(0, "MiniFilesBorderModified", { fg = light and "#df8e1d" or "#f9e2af", bg = bg })
  vim.api.nvim_set_hl(0, "MiniFilesTitle", { link = "MiniFilesNormal" })
  vim.api.nvim_set_hl(0, "MiniFilesTitleFocused", { fg = light and "#7287fd" or "#b4befe", bg = bg, bold = true })
  vim.api.nvim_set_hl(0, "MiniFilesCursorLine", { bg = light and "#ccd0da" or "#45475a" })
end

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("nv.files-colors", { clear = true }),
  desc = "Give Mini Files a soft background and matching borders",
  callback = soften_explorer,
})
soften_explorer()

vim.api.nvim_create_autocmd("User", {
  group = vim.api.nvim_create_augroup("nv.files", { clear = true }),
  pattern = "MiniFilesBufferCreate",
  desc = "Add explorer toggles and completion-style navigation",
  callback = function(event)
    local buf = event.data.buf_id
    vim.keymap.set("n", "<LocalLeader>c", "<Cmd>Realm tcd<CR>", { buf = buf, desc = "Use focused directory as tab cwd" })
    vim.keymap.set("n", "<C-n>", "j", { buf = buf, desc = "Next entry" })
    vim.keymap.set("n", "<C-p>", "k", { buf = buf, desc = "Previous entry" })
    vim.keymap.set("n", "<C-y>", function()
      files.go_in({ close_on_file = true })
    end, { buf = buf, desc = "Open entry and close on file" })
    vim.keymap.set("n", "gx", function()
      local entry = files.get_fs_entry()
      if not entry then return end
      local _, err = vim.ui.open(entry.path)
      if err then vim.notify(err, vim.log.levels.ERROR) end
    end, { buf = buf, desc = "Open entry in default app" })
    vim.keymap.set("n", "g.", function()
      show_hidden = not show_hidden
      files.refresh({ content = { filter = filter } })
    end, { buf = buf, desc = "Toggle hidden files" })
    vim.keymap.set("n", "gp", function()
      show_preview = not show_preview
      files.refresh({ windows = { preview = show_preview } })
      if not show_preview then files.trim_right() end
    end, { buf = buf, desc = "Toggle preview" })
  end,
})

vim.keymap.set("n", "<leader>e", function()
  local path = vim.api.nvim_buf_get_name(0)
  if vim.fn.haslocaldir(-1, 0) == 1 then
    path = vim.fn.getcwd()
  elseif vim.fn.filereadable(path) ~= 1 then
    path = vim.fn.expand("%:p:h")
  end
  files.open(path, false, { windows = { preview = show_preview } })
end, { desc = "Browse files with Mini Files" })
