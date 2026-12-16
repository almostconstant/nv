-- Exercise our callbacks without starting external language servers.
local get_client = vim.lsp.get_client_by_id
local enable_completion = vim.lsp.completion.enable
local highlight, clear = vim.lsp.buf.document_highlight, vim.lsp.buf.clear_references
local hl_op = vim.hl.hl_op
local first, second = vim.api.nvim_create_buf(false, true), vim.api.nvim_create_buf(false, true)
local hits = { highlight = 0, clear = 0, yank = 0 }
local function refs(buf)
  return vim.api.nvim_get_autocmds({ group = "nv.lsp_references", buf = buf })
end
local ok, err = xpcall(function()
  vim.lsp.get_client_by_id = function(id)
    assert(id == 12345)
    return { id = id, supports_method = function(_, method)
      if method == "textDocument/completion" then return true end
      assert(method == "textDocument/documentHighlight")
      return true
    end }
  end
  vim.lsp.completion.enable = function(enable, id, buf, opts)
    assert(enable and id == 12345 and opts.autotrigger)
    hits.completion = buf
  end
  vim.lsp.buf.document_highlight = function() hits.highlight = hits.highlight + 1 end
  vim.lsp.buf.clear_references = function() hits.clear = hits.clear + 1 end
  vim.hl.hl_op = function() hits.yank = hits.yank + 1 end
  local function attach(buf)
    vim.api.nvim_exec_autocmds("LspAttach", { group = "nv.lsp_attach", buf = buf, data = { client_id = 12345 } })
  end
  attach(first)
  assert(hits.completion == first, "Enable completion in the attached buffer")
  local count = #refs(first)
  assert(count == 4, "Install hold/move handlers for both modes")
  attach(first)
  assert(#refs(first) == count, "Reattaching does not duplicate reference handlers")
  attach(second)
  assert(#refs(first) == count and #refs(second) == count, "Preserve other buffers' handlers")
  vim.api.nvim_buf_call(first, function()
    vim.api.nvim_exec_autocmds("CursorHold", { group = "nv.lsp_references", buf = first })
    vim.api.nvim_exec_autocmds("CursorMoved", { group = "nv.lsp_references", buf = first })
    vim.api.nvim_buf_set_lines(first, 0, -1, false, { "yank me" })
    vim.cmd("normal! yy")
  end)
  assert(hits.highlight == 1 and hits.clear == 1, "Reference callbacks still execute")
  assert(hits.yank == 1, "TextYankPost calls tagged vim.hl.hl_op")
end, debug.traceback)
vim.lsp.get_client_by_id = get_client
vim.lsp.completion.enable = enable_completion
vim.lsp.buf.document_highlight, vim.lsp.buf.clear_references = highlight, clear
vim.hl.hl_op = hl_op
vim.api.nvim_buf_delete(first, { force = true })
vim.api.nvim_buf_delete(second, { force = true })
assert(ok, err)
-- Exercise the native Kitty encoder without a terminal or a capability probe.
local supported, send = vim.ui.img._supported, vim.api.nvim_ui_send
local sequences = {}
vim.ui.img._supported = function() return true end
vim.api.nvim_ui_send = function(data) table.insert(sequences, data) end
local repo = vim.fs.dirname(vim.uv.fs_realpath(vim.fn.stdpath("config") .. "/tests"))
vim.cmd.Image(repo .. "/docs/assets/markdown-shapes.png")
assert(sequences[1]:find("a=t", 1, true) and sequences[#sequences]:find("a=p", 1, true), "Send and place PNG")
vim.cmd.Image()
assert(sequences[#sequences]:find("a=d", 1, true), "Remove the displayed image")
vim.ui.img._supported, vim.api.nvim_ui_send = supported, send
print("Runtime API callback checks passed")
