vim.opt.completeopt = { "menuone", "noselect", "popup" }

vim.keymap.set("i", "<C-Space>", vim.lsp.completion.get, { desc = "Request LSP completion" })

local group = vim.api.nvim_create_augroup("nv.lsp_completion", { clear = true })

vim.api.nvim_create_autocmd("LspAttach", {
  group = group,
  desc = "Enable native LSP completion",
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    if client:supports_method("textDocument/completion") then
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
    end
  end,
})

vim.lsp.enable({
  "bashls",
  "basedpyright",
  "cssls",
  "gopls",
  "html",
  "jsonls",
  "lua_ls",
  "terraformls",
  "ts_ls",
  "yamlls",
})
