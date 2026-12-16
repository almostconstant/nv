#!/usr/bin/env bash
# Start the full config in isolation to catch Lua and plugin integration failures.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
launcher=${1:-nvim}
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

# An empty XDG tree has no Norwegian dictionary; a headless test cannot answer its download prompt.
NVIM_APPNAME=nv "$launcher" --headless -i NONE --cmd 'set eventignore+=SpellFileMissing' \
  '+lua if vim.v.errmsg ~= "" then print(vim.v.errmsg); vim.cmd.cquit(1) end' \
  '+lua for _, name in ipairs({ "statusline", "files", "tabline", "batteries", "editing", "native", "runtime", "markdown", "realm", "remote" }) do
    local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/" .. name .. ".lua")
    if not ok or vim.v.errmsg ~= "" then print(err or vim.v.errmsg); vim.cmd.cquit(1) end
  end' \
  +qa

# Native directory handling starts at VimEnter.
NVIM_APPNAME=nv "$launcher" --headless -i NONE . \
  '+lua vim.schedule(function()
    local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/directory.lua")
    if not ok or vim.v.errmsg ~= "" then print(err or vim.v.errmsg); vim.cmd.cquit(1) end
    vim.cmd.qa()
  end)'

echo "Full config check passed"
