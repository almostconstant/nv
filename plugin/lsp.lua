vim.lsp.config("*", {
  capabilities = require("blink.cmp").get_lsp_capabilities(),
})

vim.lsp.config("lua_ls", {
  settings = {
    Lua = {
      workspace = {
        library = { vim.env.VIMRUNTIME },
      },
    },
  },
})

local attach_group = vim.api.nvim_create_augroup("nv.lsp_attach", { clear = true })
local reference_group = vim.api.nvim_create_augroup("nv.lsp_references", { clear = true })

---@param ev vim.api.keyset.create_autocmd.callback_args
local function on_lsp_attach(ev)
  local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
  if client:supports_method("textDocument/documentHighlight") then
    vim.api.nvim_clear_autocmds({ group = reference_group, buffer = ev.buf })
    vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
      group = reference_group,
      buffer = ev.buf,
      desc = "Highlight references under cursor",
      callback = function()
        vim.lsp.buf.document_highlight()
      end,
    })
    vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
      group = reference_group,
      buffer = ev.buf,
      desc = "Clear reference highlights",
      callback = function()
        vim.lsp.buf.clear_references()
      end,
    })
  end
end

vim.api.nvim_create_autocmd("LspAttach", {
  group = attach_group,
  desc = "Enable native LSP features",
  callback = on_lsp_attach,
})

vim.lsp.enable({
  "bashls",
  "basedpyright",
  "clangd",
  "cssls",
  "dockerls",
  "gopls",
  "html",
  "jsonls",
  "lua_ls",
  "marksman",
  "nixd",
  "ruff",
  "sqls",
  "terraformls",
  "ts_ls",
  "yamlls",
})
