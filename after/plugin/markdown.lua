local headings = {}
for level = 1, 6 do
  headings["heading_" .. level] = { sign = "", hl = "@markup.heading." .. level .. ".markdown" }
end
for level = 1, 2 do
  headings["setext_" .. level] = { sign = "", hl = "@markup.heading." .. level .. ".markdown" }
end

-- Presentation only. Reading/source transitions live in nv.markdown.
require("markview").setup({
  preview = { enable = false, map_gx = false },
  markdown = {
    headings = headings,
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
    -- nv.markdown owns document images so source mode can remove them reliably.
    doc = { enabled = false },
  },
})

require("livepreview.config").set({ dynamic_root = true })
require("nv.markdown").setup()
