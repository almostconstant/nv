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

printf '[1/4] Building nv (Nix evaluation and downloads may take a while)...\n' >&2
package=$(nix-build --verbose "$repo/nv.nix" --out-link "$repo/result")
printf '%s\n' "$package"
printf '[2/4] Checking startup...\n' >&2
bash "$repo/tests/smoke.sh"

printf '\n[3/4] Linking config: %s\n' "$config" >&2
if [[ ! -L "$config" ]]; then
  mkdir -p "$(dirname "$config")"
  ln -s "$repo" "$config"
fi

printf '[4/4] Installing into Nix profile...\n' >&2
# Nix 2.28 has install; newer versions call it add.
if nix --extra-experimental-features nix-command profile add --help >/dev/null 2>&1; then
  action=add
else
  action=install
fi
nix --extra-experimental-features nix-command profile remove --regex '^nv(-[0-9]+)?$'
nix --extra-experimental-features nix-command profile "$action" "$package"
printf 'Installed nv. Ensure your Nix profile bin directory is on PATH, then run nv.\n'
