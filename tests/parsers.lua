-- Test every configured filetype plus Markdown's injected inline parser.
dofile(arg[1] .. "/plugin/treesitter.lua")
local languages = { markdown_inline = true }
for _, autocmd in ipairs(vim.api.nvim_get_autocmds({ group = "nv.treesitter", event = "FileType" })) do
  languages[vim.treesitter.language.get_lang(autocmd.pattern)] = true
end
assert(vim.tbl_count(languages) == 21, "Expected 21 Tree-sitter languages")
for lang in pairs(languages) do
  assert(vim.treesitter.language.add(lang), "Missing parser: " .. lang)
  assert(vim.treesitter.get_string_parser("test\n", lang):parse()[1], "Cannot parse: " .. lang)
  assert(vim.treesitter.query.get(lang, "highlights"), "Missing highlights: " .. lang)
end
