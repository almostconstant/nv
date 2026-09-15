#!/usr/bin/env bash
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
config="${XDG_CONFIG_HOME:-$HOME/.config}/nv"

if [[ -e "$config" || -L "$config" ]]; then
  if [[ ! -L "$config" || ! "$config" -ef "$repo" ]]; then
    printf 'Refusing existing config path: %s\n' "$config" >&2
    exit 1
  fi
fi

nix-build "$repo/nv.nix" --out-link "$repo/result"
bash "$repo/tests/smoke.sh"

if [[ ! -L "$config" ]]; then
  mkdir -p "$(dirname "$config")"
  ln -s "$repo" "$config"
fi

# Nix 2.28 has install; newer versions call it add.
if nix --extra-experimental-features nix-command profile add --help >/dev/null 2>&1; then
  action=add
else
  action=install
fi
nix --extra-experimental-features nix-command profile "$action" "$(readlink "$repo/result")"
printf 'Installed nv. Ensure your Nix profile bin directory is on PATH, then run nv.\n'
