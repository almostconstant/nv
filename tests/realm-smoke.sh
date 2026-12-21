#!/usr/bin/env bash
# Portable Realm smoke for test-full or focused runs; no plugin downloads or real Realm.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
launcher=${1:-"$repo/result/bin/nv"}
if [[ ! -d $repo/lua/realm ]]; then
  echo 'Missing lua/realm/; run against the integrated Realm plugin.' >&2
  exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tmp=$(cd "$tmp" && pwd -P)
export NVIM_LOG_FILE=/dev/null XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$tmp/cache"
unset MONARCH_REALM_ROOT LUA_PATH LUA_CPATH
export REALM_SMOKE_RTP="$tmp/runtime"
mkdir -p "$REALM_SMOKE_RTP"/{plugin,lua}
cp "$repo/plugin/realm.lua" "$REALM_SMOKE_RTP/plugin/"
cp -R "$repo/lua/realm" "$REALM_SMOKE_RTP/lua/"

root="$tmp/sample"
province="$root/provinces/tools/editor"
for dir in "$root" "$province"; do
  mkdir -p "$dir/notes"
  touch "$dir/MAP.md" "$dir/notes/start % here.md"
done
touch "$province/source.txt"

smoke() {
  "$launcher" --headless -n -i NONE -u "$repo/tests/realm-smoke.lua" \
    '+if v:errmsg != "" | cquit | endif' "$province/source.txt"
}
smoke
export MONARCH_REALM_ROOT="$root"
smoke
