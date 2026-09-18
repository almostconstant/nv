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
      checked = { text = "☑", hl = "DiagnosticOk" },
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
