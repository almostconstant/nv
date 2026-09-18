local function set_colors()
  local color = vim.o.background == "light" and "#40a02b" or "#83ae85"
  vim.api.nvim_set_hl(0, "NvMarkdownCheckboxChecked", { fg = color })
end

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("nv.markdown-colors", { clear = true }),
  desc = "Apply quiet Markdown accents",
  callback = set_colors,
})
set_colors()

local headings = {}
for level = 1, 6 do
  headings["heading_" .. level] = { sign = "", hl = "@markup.heading." .. level .. ".markdown" }
end
for level = 1, 2 do
  headings["setext_" .. level] = { style = "simple", sign = "", hl = "@markup.heading." .. level .. ".markdown" }
end

require("markview").setup({
  preview = { map_gx = false },
  markdown = {
    headings = headings,
    horizontal_rules = { enable = false },
    code_blocks = { sign = false, style = "simple" },
    list_items = {
      marker_minus = { text = "·", hl = "Comment" },
      marker_plus = { text = "·", hl = "Comment" },
      marker_star = { text = "·", hl = "Comment" },
    },
  },
  markdown_inline = {
    checkboxes = {
      unchecked = { text = "☐", hl = "Comment" },
      checked = { text = "☑", hl = "NvMarkdownCheckboxChecked" },
    },
  },
})

require("snacks").setup({
  image = {
    enabled = true,
    math = { enabled = false },
  },
  zen = {
    toggles = { dim = false },
    win = {
      width = 80,
      backdrop = {
        transparent = false,
        win = { wo = { winhighlight = "Normal:NormalFloat", winblend = 0 } },
      },
      wo = {
        winhighlight = "Normal:NormalFloat,NormalFloat:NormalFloat",
        wrap = true,
        linebreak = true,
        number = false,
        relativenumber = false,
        signcolumn = "no",
        foldcolumn = "0",
        statuscolumn = "",
        list = false,
        colorcolumn = "",
      },
    },
  },
})

require("livepreview.config").set({ dynamic_root = true })
