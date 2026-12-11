#!/usr/bin/env bash
# No inherited Rex targets, editor state, host config, or persistent sessions.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d /tmp/nv-rex.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
touch "$tmp/init.lua"
env -i PATH="$PATH" HOME="$tmp" XDG_RUNTIME_DIR="$tmp" XDG_CONFIG_HOME="$tmp" \
  XDG_STATE_HOME="$tmp" XDG_DATA_HOME="$tmp" XDG_CACHE_HOME="$tmp" \
  REX_SERVER="unix://$tmp/rex.sock" REX_CONFIG="$tmp/init.lua" \
  nvim --clean --headless -i NONE -l tests/rex.lua
