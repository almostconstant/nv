#!/usr/bin/env bash
# No inherited Rex targets, editor state, host config, or persistent sessions.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d /tmp/nv-rex.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
touch "$tmp/init.lua"

# Read only the pinned source, independent of the plugin checkout's current HEAD.
mini=${NV_REX_MINI:-${XDG_DATA_HOME:-$HOME/.local/share}/nv/site/pack/core/opt/mini.nvim}
rev=$(python3 -c 'import json; print(json.load(open("nvim-pack-lock.json"))["plugins"]["mini.nvim"]["rev"])')
mkdir -p "$tmp/mini/lua/mini"
git -C "$mini" show "$rev:lua/mini/pick.lua" > "$tmp/mini/lua/mini/pick.lua"
echo "Mini Pick $rev"

for test in tests/rex_local.lua tests/rex.lua; do
  env -i PATH="$PATH" HOME="$tmp" XDG_RUNTIME_DIR="$tmp" XDG_CONFIG_HOME="$tmp" \
    XDG_STATE_HOME="$tmp" XDG_DATA_HOME="$tmp" XDG_CACHE_HOME="$tmp" \
    REX_SERVER="unix://$tmp/rex.sock" REX_CONFIG="$tmp/init.lua" NV_REX_MINI="$tmp/mini" \
    nvim --clean --headless -i NONE -l "$test"
done
