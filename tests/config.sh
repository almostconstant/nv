#!/usr/bin/env bash
# Start the full config in isolation to catch Lua and plugin integration failures.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
launcher=${1:-"$repo/result/bin/nv"}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/config" "$tmp/data" "$tmp/state" "$tmp/cache"
ln -s "$repo" "$tmp/config/nv"
export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache"
export NV_REPO="$repo"

NVIM_APPNAME=nv "$launcher" --headless -i NONE \
  '+lua assert(vim.v.errmsg == "", vim.v.errmsg)' \
  '+lua assert(package.loaded["lint"], "nvim-lint setup did not load")' \
  '+lua if vim.fn.maparg(" cf", "n") == "" then vim.cmd.cquit(1) end' \
  '+lua dofile(vim.env.NV_REPO .. "/after/ftplugin/lua.lua")' \
  '+lua if not vim.bo.expandtab or vim.bo.shiftwidth ~= 4 or vim.bo.softtabstop ~= 4 or vim.bo.tabstop ~= 4 then vim.cmd.cquit(1) end' \
  +qa

echo "Full config check passed"
