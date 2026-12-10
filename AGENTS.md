# Plugin updates

Use the latest compatible stable release from the upstream-maintained line.
If that line has no stable release, test its latest upstream-recommended commit
and pin the exact SHA in `nvim-pack-lock.json`. A prerelease or a tag from a
legacy branch is not a stable release for the maintained line.

At each plugin or Neovim upgrade, recheck every commit-only pin for a stable
release. For `nvim-treesitter`, look for a release that supports the parser
installer API used in `scripts/install-parsers.lua`. When a compatible release is
available, select its tag in `init.lua`, regenerate the lockfile with `vim.pack`,
and run the [plugin checks](CONTRIBUTING.md#checks) before adopting it.
