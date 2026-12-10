local set = vim.keymap.set

local function toggle_quickfix()
  if vim.fn.getqflist({ winid = 0 }).winid == 0 then
    vim.cmd.copen()
  else
    vim.cmd.cclose()
  end
end

set({ "n", "x" }, "<Space>", "<Nop>", { desc = "Disable Space default", silent = true })
set("n", "<Esc>", "<Cmd>nohlsearch<CR>", { desc = "Clear search highlight" })

set("n", "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })
set("n", "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })

set("x", "<", "<gv", { desc = "Decrease indent and keep selection" })
set("x", ">", ">gv", { desc = "Increase indent and keep selection" })
set("x", "<leader>y", [["+y]], { desc = "Yank selection to system clipboard" })
set("n", "<leader>yy", [["+yy]], { desc = "Yank line to system clipboard" })

set("n", "<leader>q", toggle_quickfix, { desc = "Toggle quickfix list" })

local terminal = require("nv.terminal")
set("n", "<leader>ts", terminal.scratch, { desc = "New scratch shell here" })
set("n", "<leader>tt", terminal.companion, { desc = "Focus or open companion shell" })
