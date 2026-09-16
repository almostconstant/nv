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

export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache"
export XDG_CONFIG_DIRS="$tmp/config-dirs"
export XDG_DATA_DIRS="$tmp/data-dirs"
mkdir -p "$XDG_CONFIG_HOME"
ln -s "$repo" "$XDG_CONFIG_HOME/nv"

# Override an inherited app name, preserve a filename containing spaces, and
# suppress interactive dictionary downloads in the isolated test environment.
NVIM_APPNAME=nvim "$launcher" --headless -i NONE \
  --cmd 'lua vim.g.loaded_spellfile_plugin = 1' "$tmp/file with spaces.txt" +qa

echo "nv smoke check passed"
