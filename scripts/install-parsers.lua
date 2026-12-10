-- Called by install.sh before it replaces the profile entry.
assert(vim.v.errmsg == "", vim.v.errmsg)
for _, plugin in ipairs(vim.pack.get(nil, { info = false })) do
  local head = vim.system({ "git", "-C", plugin.path, "rev-parse", "HEAD" }, { text = true }):wait()
  assert(head.code == 0 and vim.trim(head.stdout) == plugin.rev,
    plugin.spec.name .. " differs from the lockfile. Open result/bin/nv, review :packupdate ++lockfile, then retry.")
end

local ts = require("nvim-treesitter")
local parsers = require("nv.treesitter").parsers
ts.install(parsers):wait(300000)
ts.update(parsers):wait(300000)
for _, lang in ipairs(parsers) do
  assert(vim.treesitter.language.add(lang))
  assert(vim.treesitter.query.get(lang, "highlights"), "Missing highlights: " .. lang)
end
