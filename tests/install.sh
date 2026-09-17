#!/usr/bin/env bash
# Verify installer safety and Nix compatibility using isolated fake commands and paths.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/repo/scripts" "$tmp/repo/tests" "$tmp/bin" "$tmp/package/bin"
cp "$repo/scripts/install.sh" "$tmp/repo/scripts/install.sh"
export XDG_CONFIG_HOME="$tmp/config"
export INSTALL_LOG="$tmp/log"
export PACKAGE="$tmp/package"
export PATH="$tmp/bin:$PATH"

# Keep build, smoke, and profile operations inside this temporary fixture.
cat > "$tmp/bin/nix-build" <<'SH'
#!/usr/bin/env bash
set -eu
[[ " $* " == *' --verbose '* ]]
printf 'build\n' >> "$INSTALL_LOG"
printf '%s\n' "$PACKAGE"
exit "${BUILD_STATUS:-0}"
SH
cat > "$tmp/repo/tests/smoke.sh" <<'SH'
#!/usr/bin/env bash
printf 'smoke\n' >> "$INSTALL_LOG"
exit "${SMOKE_STATUS:-0}"
SH
cat > "$tmp/package/bin/nv" <<'SH'
#!/usr/bin/env bash
set -eu
[[ " $* " == *' --headless '* ]]
printf 'parsers\n' >> "$INSTALL_LOG"
exit "${PARSER_STATUS:-0}"
SH
cat > "$tmp/bin/nix" <<'SH'
#!/usr/bin/env bash
set -eu
if [[ "$*" == *'profile add --help' ]]; then
  exit "${ADD_HELP_STATUS:-0}"
fi
printf '%s\n' "$*" >> "$INSTALL_LOG"
SH
chmod +x "$tmp/bin/nix" "$tmp/bin/nix-build" "$tmp/package/bin/nv"
# A stale link must not override the path returned by the current build.
ln -s /nix/store/stale-nv "$tmp/repo/result"

run() { bash "$tmp/repo/scripts/install.sh"; }
: > "$INSTALL_LOG"
if BUILD_STATUS=1 run; then echo 'Expected build failure' >&2; exit 1; fi
[[ ! -e "$XDG_CONFIG_HOME/nv" && ! -L "$XDG_CONFIG_HOME/nv" ]]
if SMOKE_STATUS=1 run; then echo 'Expected smoke failure' >&2; exit 1; fi
[[ ! -e "$XDG_CONFIG_HOME/nv" && ! -L "$XDG_CONFIG_HOME/nv" ]]
: > "$INSTALL_LOG"
if PARSER_STATUS=1 run; then echo 'Expected parser failure' >&2; exit 1; fi
[[ "$XDG_CONFIG_HOME/nv" -ef "$tmp/repo" ]]
printf '%s\n' build smoke parsers > "$tmp/expected"
cmp "$tmp/expected" "$INSTALL_LOG"

: > "$INSTALL_LOG"
run > "$tmp/output" 2>&1
for stage in 'Building nv' 'Checking startup' 'Linking config' 'Installing Tree-sitter parsers' 'Installing into Nix profile'; do
  grep -F "$stage" "$tmp/output"
done
[[ "$XDG_CONFIG_HOME/nv" -ef "$tmp/repo" ]]
printf '%s\n' build smoke parsers \
  '--extra-experimental-features nix-command profile remove --regex ^nv(-[0-9]+)?$' \
  "--extra-experimental-features nix-command profile add $PACKAGE" > "$tmp/expected"
cmp "$tmp/expected" "$INSTALL_LOG"

# Existing correct link is accepted; older Nix uses install.
: > "$INSTALL_LOG"
ADD_HELP_STATUS=1 run
printf '%s\n' build smoke parsers \
  '--extra-experimental-features nix-command profile remove --regex ^nv(-[0-9]+)?$' \
  "--extra-experimental-features nix-command profile install $PACKAGE" > "$tmp/expected"
cmp "$tmp/expected" "$INSTALL_LOG"

# Never replace an existing directory or a dangling link, or build on conflict.
rm "$XDG_CONFIG_HOME/nv"
mkdir "$XDG_CONFIG_HOME/nv"
: > "$INSTALL_LOG"
if run; then echo 'Expected directory conflict' >&2; exit 1; fi
[[ -d "$XDG_CONFIG_HOME/nv" && ! -s "$INSTALL_LOG" ]]
rmdir "$XDG_CONFIG_HOME/nv"
ln -s "$tmp/missing" "$XDG_CONFIG_HOME/nv"
if run; then echo 'Expected dangling-link conflict' >&2; exit 1; fi
[[ -L "$XDG_CONFIG_HOME/nv" && ! -s "$INSTALL_LOG" ]]

echo 'Installer checks passed'
