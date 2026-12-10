local pick = require("mini.pick")
local extra = require("mini.extra")

pick.setup()
extra.setup()

local function soften_picker()
  for group, target in pairs({
    MiniPickNormal = "MiniFilesNormal",
    MiniPickBorder = "MiniFilesBorder",
    MiniPickBorderBusy = "MiniFilesBorderModified",
    MiniPickBorderText = "MiniFilesTitleFocused",
    MiniPickPrompt = "MiniFilesTitleFocused",
    MiniPickMatchCurrent = "MiniFilesCursorLine",
    MiniPickPreviewLine = "MiniFilesCursorLine",
  }) do
    vim.api.nvim_set_hl(0, group, { link = target })
  end
end

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("nv.pick-colors", { clear = true }),
  desc = "Match picker windows to Mini Files",
  callback = soften_picker,
})
soften_picker()

local set = vim.keymap.set

---@param scope "references"|"document_symbol"|"workspace_symbol_live"
---@return fun()
local function lsp(scope)
  return function()
    extra.pickers.lsp({ scope = scope })
  end
end

set("n", "<leader>ff", pick.builtin.files, { desc = "Find files" })
set("n", "<leader>fF", function()
  pick.builtin.cli({
    command = { "rg", "--files", "--color=never", "--no-ignore-vcs", "--glob", "!**/node_modules/**", "--glob", "!**/.venv/**" },
  }, { source = { name = "Deep files" } })
end, { desc = "Find ignored files" })
set("n", "<leader>fg", pick.builtin.grep_live, { desc = "Find text" })
set("n", "<leader>fb", pick.builtin.buffers, { desc = "Find buffers" })
set("n", "<leader>fh", pick.builtin.help, { desc = "Find help" })
set("n", "<leader>fr", lsp("references"), { desc = "Find references" })
set("n", "<leader>fs", lsp("document_symbol"), { desc = "Find document symbols" })
set("n", "<leader>fS", lsp("workspace_symbol_live"), { desc = "Find workspace symbols" })
set("n", "<leader>fd", extra.pickers.diagnostic, { desc = "Find diagnostics" })
set("n", "<leader>fp", "<Cmd>Realm provinces<CR>", { desc = "Find province" })
set("n", "<leader>fk", extra.pickers.keymaps, { desc = "Find keymaps" })
set("n", "<leader>f.", pick.builtin.resume, { desc = "Resume picker" })
