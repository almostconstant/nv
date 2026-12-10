# List available tasks.
default:
    @just --list

# Build the pinned Neovim launcher.
build:
    nix-build --verbose nv.nix

# Check Lua and shell syntax without building or loading plugins.
check:
    bash scripts/check.sh

# Start the full config with isolated plugin data.
test-config: check
    bash tests/config.sh

# Build and check the isolated launcher.
test-launcher: build
    bash tests/smoke.sh

# Run every check before release.
test-full: check test-launcher
    NV_TEST_FORMATTERS=1 bash tests/config.sh ./result/bin/nv

# Build, check, link the config, and install into the Nix user profile.
install:
    bash scripts/install.sh
