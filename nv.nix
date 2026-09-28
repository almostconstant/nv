{ pkgs ? import (builtins.fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/c7def046b9a883d46974757852106483d741586f.tar.gz";
    sha256 = "0vplppav4izj2462i00a3vd0nbvaj6dbp4m582ndfhhnf8688579";
  }) {} }:

assert pkgs.lib.versions.majorMinor pkgs.neovim.version == "0.12";

pkgs.writeShellApplication {
  name = "nv";
  runtimeInputs = with pkgs; [
    neovim
    git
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
