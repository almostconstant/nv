# Plugin updates

Use the latest compatible stable release from the upstream-maintained line.
If that line has no stable release, test its latest upstream-recommended commit
and pin the exact SHA in `nvim-pack-lock.json`. A prerelease or a tag from a
legacy branch is not a stable release for the maintained line.

At each plugin or Neovim upgrade, recheck every commit-only pin for a stable
release. When a compatible release is available, select its tag in `init.lua`,
regenerate the lockfile with `vim.pack`,
and run the [plugin checks](CONTRIBUTING.md#checks) before adopting it.

# Changelog

Record user-visible changes under [Unreleased](CHANGELOG.md#unreleased).
After deployment, move the shipped entries under the deployment date
(`YYYY-MM-DD`), newest first. Keep the Unreleased heading.

# Neovim checks in a sandbox

For one-off headless Neovim commands, set `NVIM_LOG_FILE=/dev/null` on the
command. If you need the diagnostic log, set `NVIM_LOG_FILE` to an absolute path
inside a writable temporary directory. Neovim falls back to `./nvim.log` when
its normal log directory is unwritable. The syntax check already handles this.
