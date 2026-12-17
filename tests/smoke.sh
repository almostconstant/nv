#!/usr/bin/env bash
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
launcher=${1:-"$repo/result/bin/nv"}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache"
export XDG_CONFIG_DIRS="$tmp/config-dirs"
export XDG_DATA_DIRS="$tmp/data-dirs"
export NV_TEST_FILE="$tmp/file with spaces.txt"
NVIM_APPNAME=nvim "$launcher" --headless -u NONE -i NONE "$NV_TEST_FILE" \
  '+lua local v = vim.version(); if v.major ~= 0 or v.minor ~= 13 or v.prerelease or vim.env.NVIM_APPNAME ~= "nv" then print("Expected the stable nv 0.13 launcher"); vim.cmd.cquit(1) end' \
  '+lua if vim.fn.argc() ~= 1 or vim.fn.argv(0) ~= vim.env.NV_TEST_FILE then print("Launcher lost the filename"); vim.cmd.cquit(1) end' \
  +qa

"$launcher" -u NONE -i NONE -l "$repo/tests/parsers.lua" "$repo"
echo "nv smoke check passed"
