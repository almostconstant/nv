# List available tasks.
default:
    @just --list

# Build the pinned Neovim launcher.
build:
    nix-build --verbose nv.nix

# Build and run isolated startup and installer checks.
test: build
    bash tests/smoke.sh
    bash tests/install.sh

# Build, check, link the config, and install into the Nix user profile.
install:
    bash scripts/install.sh
