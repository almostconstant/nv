{ pkgs ? import (builtins.fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/653484a3d796a821f8462a3a1d415ac89183c52c.tar.gz";
    sha256 = "1hzwcz67i3psysbvr7zakynsshc2zpxzbark5qg9zykhr8c31a0b";
  }) {} }:

assert builtins.match "0[.]13[.][0-9]+" pkgs.neovim.version != null;

pkgs.writeShellApplication {
  name = "nv";
  runtimeInputs = with pkgs; [
    neovim
    git
    just
    curl
    imagemagick
    gnutar
    tree-sitter
    stdenv.cc
    bash-language-server
    basedpyright
    clang-tools
    dockerfile-language-server
    gopls
    hadolint
    terraform-ls
    yaml-language-server
    vscode-langservers-extracted
    typescript-language-server
    lua-language-server
    marksman
    nixd
    nixfmt
    prettier
    shfmt
    stylua
    taplo
    ripgrep
    ruff
    shellcheck
    sqlfluff
    sqls
    tflint
  ];
  text = ''
    export NVIM_APPNAME=nv
    exec nvim "$@"
  '';
}
