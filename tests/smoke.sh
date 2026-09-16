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
# Exercise only launcher argument and environment handling; Neovim owns config validation.
NVIM_APPNAME=nvim "$launcher" --headless -u NONE -i NONE "$tmp/file with spaces.txt" +qa

echo "nv smoke check passed"
