local function check(dir)
  assert(vim.bo.filetype == "directory", "Use native directory buffer")
  assert(vim.fn.expand("%:p:h") == dir, "Expected directory: " .. dir)
  assert(not MiniFiles.get_explorer_state(), "Do not open Mini Files automatically")
end

check(vim.fn.getcwd())
local config = vim.fn.stdpath("config")
vim.cmd.edit(vim.fn.fnameescape(config .. "/init.lua"))
vim.api.nvim_feedkeys("-", "xt", false)
check(config)
vim.cmd.lcd(vim.fn.fnameescape(vim.fn.stdpath("data")))
vim.cmd.edit(".")
check(vim.fn.getcwd())
