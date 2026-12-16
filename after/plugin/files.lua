local files = require("mini.files")
local show_hidden, show_preview = true, false

local function filter(entry)
  return show_hidden or entry.name:sub(1, 1) ~= "."
end

files.setup({
  content = { filter = filter },
  options = { use_as_default_explorer = false, permanent_delete = false },
})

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
