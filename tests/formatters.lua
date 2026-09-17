-- Opt-in packaged-tool checks: NV_TEST_FORMATTERS=1 bash tests/config.sh <nv-launcher>
local conform = require("conform")
assert(vim.fn.executable("nixd") == 1, "Package nixd")
for _, formatter in ipairs({ "stylua", "nixfmt", "shfmt", "ruff_format", "taplo", "prettier" }) do
  assert(conform.get_formatter_info(formatter).available, "Package formatter: " .. formatter)
end

for _, sample in ipairs({
  { ft = "nix", text = "{a=1;}", expected = "a = 1;" },
  { ft = "json", text = '{"a":1}', expected = '"a": 1' },
}) do
  vim.cmd.enew({ bang = true })
  vim.cmd("noautocmd setlocal filetype=" .. sample.ft)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { sample.text })
  local err
  conform.format({ async = false }, function(format_error) err = format_error end)
  assert(not err, err)
  assert(table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find(sample.expected, 1, true), "Format " .. sample.ft)
  vim.cmd.bwipeout({ bang = true })
end
