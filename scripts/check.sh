#!/usr/bin/env bash
# Check configuration syntax without building or loading plugins.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)

find "$repo/scripts" "$repo/tests" -name '*.sh' -exec bash -n {} +
while IFS= read -r -d '' file; do
  NVIM_LOG_FILE=/dev/null NV_LUA_FILE="$file" nvim --clean --headless -u NONE -i NONE \
    '+lua local _, err = loadfile(vim.env.NV_LUA_FILE); if err then io.stderr:write(err .. "\n"); vim.cmd.cquit(1) end' \
    +qa
done < <(find "$repo" -path "$repo/.git" -prune -o -name '*.lua' -type f -print0)

echo "Syntax checks passed"
