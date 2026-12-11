#!/usr/bin/env bash
# Run only the named remote editor checks offline, without loading user configuration.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
launcher=${1:-nvim}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

export XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$tmp/cache" XDG_RUNTIME_DIR="$tmp/run"
mkdir -m 700 "$XDG_RUNTIME_DIR"
export NV_TEST_REMOTE_REPO="$repo"
NVIM_APPNAME=nv "$launcher" --headless -u NONE -i NONE \
  '+lua local ok, err = pcall(function()
    dofile(vim.env.NV_TEST_REMOTE_REPO .. "/plugin/remote.lua")
    dofile(vim.env.NV_TEST_REMOTE_REPO .. "/tests/remote.lua")
  end)
  if not ok or vim.v.errmsg ~= "" then print(err or vim.v.errmsg); vim.cmd.cquit(1) end' \
  +qa
