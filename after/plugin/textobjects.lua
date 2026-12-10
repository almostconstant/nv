require("nvim-treesitter-textobjects").setup({})

local select = require("nvim-treesitter-textobjects.select")

---@param lhs string
---@param capture string
---@param desc string
local function map(lhs, capture, desc)
  vim.keymap.set({ "x", "o" }, lhs, function()
    select.select_textobject(capture, "textobjects")
  end, { desc = desc })
end

map("af", "@function.outer", "Around function")
map("if", "@function.inner", "Inside function")
map("ac", "@class.outer", "Around class")
map("ic", "@class.inner", "Inside class")
map("aa", "@parameter.outer", "Around parameter")
map("ia", "@parameter.inner", "Inside parameter")
map("ai", "@conditional.outer", "Around conditional")
map("ii", "@conditional.inner", "Inside conditional")
-- Keep native al/il line text objects available.
map("aL", "@loop.outer", "Around loop")
map("iL", "@loop.inner", "Inside loop")
map("a/", "@comment.outer", "Around comment")
map("i/", "@comment.inner", "Inside comment")
