local files = require("mini.files")

files.setup({
  options = { use_as_default_explorer = false, permanent_delete = false },
  windows = { preview = true },
})

vim.keymap.set("n", "<leader>e", function()
  local path = vim.api.nvim_buf_get_name(0)
  files.open(vim.fn.filereadable(path) == 1 and path or vim.fn.expand("%:p:h"), false)
end, { desc = "Browse files with Mini Files" })
