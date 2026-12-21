# List available tasks.
default:
    @just --list

# Build the pinned Neovim launcher.
build:
    nix-build --verbose nv.nix

# Check Lua and shell syntax without building or loading plugins.
check:
    bash scripts/check.sh

# Load the config in the packaged editor with isolated plugin data.
test-config: check build
    bash tests/config.sh

# Build and check the isolated launcher.
test-launcher: build
    bash tests/smoke.sh

# Smoke-test the portable Realm plugin without Mini.
test-realm: build
    bash tests/realm-smoke.sh

# Run every check before release.
test-full: test-launcher test-config test-realm

# Build, check, link the config, and install into the Nix user profile.
install:
    bash scripts/install.sh
