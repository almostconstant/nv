#!/usr/bin/env bash
# Start the full config in isolation to catch Lua and plugin integration failures.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
launcher=${1:-nvim}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/config" "$tmp/data" "$tmp/state" "$tmp/cache"
ln -s "$repo" "$tmp/config/nv"
export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache"
# Never query a developer's real realm during isolated configuration tests.
unset MONARCH_REALM_ROOT

NVIM_APPNAME=nv "$launcher" --headless -i NONE \
  '+lua if vim.v.errmsg ~= "" then vim.cmd.cquit(1) end' \
  '+lua local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/statusline.lua"); if not ok then print(err); vim.cmd.cquit(1) end' \
  '+lua local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/files.lua"); if not ok then print(err); vim.cmd.cquit(1) end' \
  '+lua local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/tabline.lua"); if not ok then print(err); vim.cmd.cquit(1) end' \
  '+lua local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/batteries.lua"); if not ok then print(err); vim.cmd.cquit(1) end' \
  '+lua local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/editing.lua"); if not ok then print(err); vim.cmd.cquit(1) end' \
  '+lua local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/markdown.lua"); if not ok then print(err); vim.cmd.cquit(1) end' \
  '+lua if vim.env.NV_TEST_FORMATTERS == "1" then local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/formatters.lua"); if not ok then print(err); vim.cmd.cquit(1) end end' \
  '+lua local ok, err = pcall(dofile, vim.fn.stdpath("config") .. "/tests/realm.lua"); if not ok then print(err); vim.cmd.cquit(1) end; if vim.v.errmsg ~= "" then print(vim.v.errmsg); vim.cmd.cquit(1) end' \
  +qa

echo "Full config check passed"
