# List available tasks.
default:
    @just --list

# Build the pinned Neovim launcher.
build:
    nix-build --verbose nv.nix

# Build and run fast isolated launcher and installer checks.
test: build
    bash tests/smoke.sh
    bash tests/install.sh

# Run fast checks, then start the full config with isolated plugin data.
test-full: test
    bash tests/config.sh

# Build, check, link the config, and install into the Nix user profile.
install:
    bash scripts/install.sh
