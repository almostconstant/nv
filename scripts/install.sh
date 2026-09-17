#!/usr/bin/env bash
# Build and verify nv, link this repo as its config, then install it into the Nix profile.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
config="${XDG_CONFIG_HOME:-$HOME/.config}/nv"

if [[ -e "$config" || -L "$config" ]]; then
  if [[ ! -L "$config" || ! "$config" -ef "$repo" ]]; then
    printf 'Refusing existing config path: %s\n' "$config" >&2
    exit 1
  fi
fi

printf '[1/5] Building nv (Nix evaluation and downloads may take a while)...\n' >&2
package=$(nix-build --verbose "$repo/nv.nix" --out-link "$repo/result")
printf '%s\n' "$package"
printf '[2/5] Checking startup...\n' >&2
bash "$repo/tests/smoke.sh"

printf '\n[3/5] Linking config: %s\n' "$config" >&2
if [[ ! -L "$config" ]]; then
  mkdir -p "$(dirname "$config")"
  ln -s "$repo" "$config"
fi

printf '[4/5] Installing Tree-sitter parsers...\n' >&2
"$package/bin/nv" --headless -i NONE \
  '+lua local ts = require("nvim-treesitter"); local parsers = require("nv.treesitter").parsers; ts.install(parsers):wait(300000); ts.update(parsers):wait(300000)' \
  +qa

printf '[5/5] Installing into Nix profile...\n' >&2
# Nix 2.28 has install; newer versions call it add.
if nix --extra-experimental-features nix-command profile add --help >/dev/null 2>&1; then
  action=add
else
  action=install
fi
nix --extra-experimental-features nix-command profile remove --regex '^nv(-[0-9]+)?$'
nix --extra-experimental-features nix-command profile "$action" "$package"
printf 'Installed nv. Ensure your Nix profile bin directory is on PATH, then run nv.\n'
