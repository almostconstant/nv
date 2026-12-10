local clue = require("mini.clue")

clue.setup({
  triggers = {
    { mode = { "n", "x" }, keys = "<Leader>" },
    { mode = { "n", "x" }, keys = "<LocalLeader>" },
    { mode = "n", keys = "[" },
    { mode = "n", keys = "]" },
    { mode = "i", keys = "<C-x>" },
    { mode = { "n", "x" }, keys = "g" },
    { mode = { "n", "x" }, keys = "'" },
    { mode = { "n", "x" }, keys = "`" },
    { mode = { "n", "x" }, keys = '"' },
    { mode = { "i", "c" }, keys = "<C-r>" },
    { mode = "n", keys = "<C-w>" },
    { mode = { "n", "x" }, keys = "z" },
    { mode = { "n", "x" }, keys = "s" },
  },
  clues = {
    clue.gen_clues.square_brackets(),
    clue.gen_clues.builtin_completion(),
    clue.gen_clues.g(),
    clue.gen_clues.marks(),
    clue.gen_clues.registers(),
    clue.gen_clues.windows(),
    clue.gen_clues.z(),
    { mode = "n", keys = "gQ", desc = "Restore multicursors" },
    { mode = "n", keys = "zq", desc = "Place multicursors at motion targets" },
    { mode = { "n", "x" }, keys = "s", desc = "+Surround" },
    { mode = { "n", "x" }, keys = "gS", desc = "Toggle split/join" },
  },
})

-- Mini Clue 0.18 still wraps Q as macro replay; 0.13 uses Q for multicursors.
if vim.fn.maparg("Q", "n", false, true).desc == "Execute macro without 'mini.clue' triggers" then
  vim.keymap.del("n", "Q")
end
vim.keymap.set("n", "<leader>Q", function()
  local register = vim.fn.reg_recorded()
  return register == "" and "" or "@" .. register
end, { expr = true, remap = true, desc = "Replay last recorded macro" })

local function soften_clues()
  for group, target in pairs({
    MiniClueBorder = "MiniFilesBorder",
    MiniClueDescGroup = "MiniFilesTitleFocused",
    MiniClueDescSingle = "MiniFilesNormal",
    MiniClueNextKey = "MiniFilesTitleFocused",
    MiniClueNextKeyWithPostkeys = "MiniFilesBorderModified",
    MiniClueSeparator = "MiniFilesBorder",
    MiniClueTitle = "MiniFilesTitleFocused",
  }) do
    vim.api.nvim_set_hl(0, group, { link = target })
  end
end

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("nv.clue-colors", { clear = true }),
  desc = "Match key hints to Mini Files",
  callback = soften_clues,
})
soften_clues()

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("nv.clue", { clear = true }),
  desc = "Refresh clues after filetype mappings load",
  callback = function(event) clue.ensure_buf_triggers(event.buf) end,
})
