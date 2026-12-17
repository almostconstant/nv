#!/usr/bin/env bash
# Start the full config in isolation to catch Lua and plugin integration failures.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
launcher=${1:-"$repo/result/bin/nv"}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/config/nv" "$tmp/data" "$tmp/state" "$tmp/cache"
# vim.pack can rewrite the lockfile even when plugin installation fails.
cp "$repo/nvim-pack-lock.json" "$tmp/config/nv/"
for entry in init.lua plugin lua after tests; do
  ln -s "$repo/$entry" "$tmp/config/nv/$entry"
done
export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache"
# Never query a developer's real realm during isolated configuration tests.
unset MONARCH_REALM_ROOT

export NVIM_APPNAME=nv

# vim.notify warnings don't set v:warningmsg. Keep vim.pack progress informational.
"$launcher" --headless -i NONE \
  --cmd 'lua local notify = vim.notify; vim.notify = function(msg, level, opts)
    if level and level >= vim.log.levels.WARN then vim.v.warningmsg = msg end
    return notify(msg, level, opts)
  end' \
  '+autocmd VimEnter * lua vim.schedule(function()
    if vim.v.errmsg ~= "" or vim.v.warningmsg ~= "" then vim.cmd.cquit(1) end
    vim.cmd.qa()
  end)'
echo "Config startup passed"

# Synthetic files need neither running servers nor spell dictionary downloads.
"$launcher" --headless -i NONE --cmd 'set eventignore+=SpellFileMissing' \
  '+lua for _, c in ipairs(vim.lsp.get_configs({ enabled = true })) do vim.lsp.enable(c.name, false) end' \
  '+lua for _, name in ipairs({ "files", "tabline", "runtime", "markdown", "realm" }) do
    local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/" .. name .. ".lua")
    if not ok or vim.v.errmsg ~= "" then print(err or vim.v.errmsg); vim.cmd.cquit(1) end
  end' \
  +qa
echo "Custom behavior checks passed"
