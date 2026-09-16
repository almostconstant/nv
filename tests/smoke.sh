#!/usr/bin/env bash
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
launcher=${1:-"$repo/result/bin/nv"}
tmp=$(mktemp -d)
# Plugin installation can briefly race temporary-directory cleanup on macOS.
cleanup() {
  for _ in 1 2 3; do
    rm -rf "$tmp" 2>/dev/null && return
    sleep 1
  done
  rm -rf "$tmp"
}
trap cleanup EXIT
# Neovim resolves buffer filenames physically (macOS /var points to /private/var).
tmp=$(cd "$tmp" && pwd -P)

export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache"
export XDG_CONFIG_DIRS="$tmp/config-dirs"
export XDG_DATA_DIRS="$tmp/data-dirs"
export NV_SMOKE_ROOT="$repo"
export NV_SMOKE_TMP="$tmp"
mkdir -p "$XDG_CONFIG_HOME"
ln -s "$repo" "$XDG_CONFIG_HOME/nv"

cat > "$tmp/check.lua" <<'LUA'
local ok, err = pcall(function()
  assert(vim.v.errmsg == "", vim.v.errmsg)
  assert(vim.version().major == 0 and vim.version().minor == 12)
  assert(vim.env.NVIM_APPNAME == "nv")
  for _, kind in ipairs({ "config", "data", "state", "cache" }) do
    assert(vim.fn.stdpath(kind) == vim.env.NV_SMOKE_TMP .. "/" .. kind .. "/nv")
  end
  local expected = vim.env.NV_SMOKE_TMP .. "/file with spaces.txt"
  local actual = vim.api.nvim_buf_get_name(0)
  assert(actual == expected, ("Buffer path: expected %s, got %s"):format(expected, actual))
  assert(vim.g.mapleader == " " and vim.g.maplocalleader == "\\")
  assert(vim.g.netrw_banner == 0 and vim.g.netrw_browse_split == 0)
  assert(vim.g.netrw_liststyle == 3)
  assert(vim.o.number and vim.o.ignorecase and vim.o.smartcase)
  assert(vim.o.splitright and vim.o.splitbelow)
  assert(vim.o.mouse == "ar")
  assert(vim.o.colorcolumn == "80")
  assert(vim.o.showmatch and vim.o.list)
  assert(vim.diagnostic.config().virtual_text)
  assert(vim.deep_equal(vim.opt.completeopt:get(), { "menuone", "noselect", "popup" }))
  for _, server in ipairs({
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
  }) do
    assert(vim.lsp.config[server], server .. " config is missing")
    assert(vim.lsp.is_enabled(server), server .. " is not enabled")
  end
  for _, executable in ipairs({
    "basedpyright-langserver",
    "bash-language-server",
    "gopls",
    "lua-language-server",
    "terraform-ls",
    "typescript-language-server",
    "vscode-css-language-server",
    "vscode-html-language-server",
    "vscode-json-language-server",
    "yaml-language-server",
  }) do
    assert(vim.fn.executable(executable) == 1, executable .. " is unavailable")
  end
  assert(vim.fn.maparg("<C-Space>", "i", false, true).desc == "Request LSP completion")
  assert(#vim.api.nvim_get_autocmds({ group = "nv.lsp_completion", event = "LspAttach" }) == 1)
  local listchars = vim.opt.listchars:get()
  assert(listchars.eol == "↵" and listchars.tab == "» ")
  assert(listchars.trail == "·" and listchars.nbsp == "␣")
  assert(not vim.api.nvim_get_option_value("wrap", { scope = "global" }))
  assert(vim.bo.filetype == "text")
  assert(vim.wo.wrap and vim.wo.linebreak and vim.wo.breakindent)
  assert(vim.wo.spell and vim.bo.spelllang == "en,nb")
  assert(vim.fn.maparg("<localleader>w", "n", false, true).desc == "Toggle wrapping")
  assert(vim.fn.maparg("<localleader>s", "n", false, true).desc == "Toggle spelling")
  vim.cmd("ToggleWrap")
  assert(not vim.wo.wrap and not vim.wo.linebreak and not vim.wo.breakindent)
  vim.cmd("ToggleWrap")
  assert(vim.wo.wrap and vim.wo.linebreak and vim.wo.breakindent)
  local markdown = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_current_buf(markdown)
  vim.wo.wrap, vim.wo.linebreak, vim.wo.breakindent = false, false, false
  vim.bo.filetype = "markdown"
  assert(vim.wo.wrap and vim.wo.linebreak and vim.wo.breakindent)
  assert(vim.wo.spell and vim.bo.spelllang == "en,nb")
  assert(vim.fn.maparg("<localleader>w", "n", false, true).desc == "Toggle wrapping")
  assert(vim.fn.maparg("<localleader>s", "n", false, true).desc == "Toggle spelling")
  vim.bo.filetype = "lua"
  assert(vim.tbl_isempty(vim.fn.maparg("<localleader>w", "n", false, true)))
  assert(vim.tbl_isempty(vim.fn.maparg("<localleader>s", "n", false, true)))
  -- Silent ftplugin cleanup can leave handled unmap errors in v:errmsg.
  vim.v.errmsg = ""
  assert(vim.fn.maparg("<Esc>", "n", false, true).desc == "Clear search highlight")
  assert(vim.fn.maparg("<Space>", "n", false, true).desc == "Disable Space default")
  assert(vim.fn.maparg("<Space>", "x", false, true).desc == "Disable Space default")
  assert(vim.fn.maparg("j", "n", false, true).expr == 1)
  assert(vim.fn.maparg("k", "n", false, true).expr == 1)
  assert(vim.fn.maparg("<", "x", false, true).rhs == "<gv")
  assert(vim.fn.maparg(">", "x", false, true).rhs == ">gv")
  assert(vim.fn.maparg("<leader>e", "n", false, true).desc == "Open file explorer")
  local clipboard_yank = vim.fn.maparg("<leader>+y", "x", false, true)
  assert(clipboard_yank.rhs == [["+y]] and clipboard_yank.desc == "Yank selection to system clipboard")
  local clipboard_line = vim.fn.maparg("<leader>+yy", "n", false, true)
  assert(clipboard_line.rhs == [["+yy]] and clipboard_line.desc == "Yank line to system clipboard")
  local file = vim.env.NV_SMOKE_ROOT .. "/plugin/autocmds.lua"
  dofile(file)
  dofile(file)
  assert(#vim.api.nvim_get_autocmds({ group = "nv.yank", event = "TextYankPost" }) == 1)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "smoke check" })
  vim.cmd.normal({ "yy", bang = true })
  assert(vim.v.errmsg == "", vim.v.errmsg)
end)
if not ok then
  io.stderr:write(tostring(err), "\n")
  vim.cmd.cquit()
end
print("nv smoke check passed")
vim.cmd("qa!")
LUA

# Override an inherited app name, preserve a filename containing spaces, and
# suppress interactive dictionary downloads in the isolated test environment.
NVIM_APPNAME=nvim "$launcher" --headless -i NONE \
  --cmd 'lua vim.g.loaded_spellfile_plugin = 1' "$tmp/file with spaces.txt" \
  '+lua dofile(vim.env.NV_SMOKE_TMP .. "/check.lua")'
