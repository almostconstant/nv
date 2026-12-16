{ pkgs ? import (builtins.fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/653484a3d796a821f8462a3a1d415ac89183c52c.tar.gz";
    sha256 = "1hzwcz67i3psysbvr7zakynsshc2zpxzbark5qg9zykhr8c31a0b";
  }) {} }:

assert builtins.match "0[.]13[.][0-9]+" pkgs.neovim.version != null;

let
  ts = pkgs.vimPlugins.nvim-treesitter;
  languages = [
    "bash" "c" "css" "dockerfile" "go" "html" "javascript" "json" "lua"
    "markdown" "markdown_inline" "nix" "perl" "python" "rust" "sql"
    "terraform" "toml" "tsx" "typescript" "yaml"
  ];
  treesitter = pkgs.symlinkJoin {
    name = "nv-treesitter";
    # Include inherited queries such as ecma, jsx, html_tags and hcl.
    paths = pkgs.lib.unique (pkgs.lib.concatMap (lang:
      [ ts.parsers.${lang} ts.queries.${lang} ] ++ (ts.queries.${lang}.dependencies or [])
    ) languages);
  };
in
pkgs.writeShellApplication {
  name = "nv";
  runtimeInputs = with pkgs; [
    neovim
    git
    bash-language-server
    basedpyright
    clang-tools
    dockerfile-language-server
    gopls
    terraform-ls
    yaml-language-server
    vscode-langservers-extracted
    typescript-language-server
    lua-language-server
    marksman
    nixd
    ripgrep
    ruff
    sqls
  ];
  text = ''
    export NVIM_APPNAME=nv
    exec nvim --cmd "set runtimepath^=${treesitter}" "$@"
  '';
}
