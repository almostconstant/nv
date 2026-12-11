local system, notify = vim.system, vim.notify
local rex, kitty, socket, path = vim.env.REX_BLOCK, vim.env.KITTY_WINDOW_ID, vim.env.KITTY_LISTEN_ON, vim.env.PATH
local launches, notices = {}, {}
vim.system = function(argv, ...)
  if argv[1] == "rex" or argv[1] == "kitten" then
    launches[#launches + 1] = argv
    return
  end
  return system(argv, ...)
end
vim.notify = function(msg) notices[#notices + 1] = msg end
local dir = vim.fn.tempname() .. " task project"
local sub = dir .. "/sub"
vim.fn.mkdir(sub, "p")
vim.cmd.tabnew()
vim.cmd.tcd(vim.fn.fnameescape(sub))
vim.cmd.lcd("/")
local function wait(f) assert(vim.wait(4000, f), vim.inspect(notices)) end
local function just_error(cmd, text)
  local n, before = #notices, #launches
  vim.cmd(cmd)
  wait(function() return #notices > n end)
  assert(notices[#notices]:find(text, 1, true) and #launches == before, vim.inspect(notices))
end
local function complete(line) return vim.fn.getcompletion(line, "cmdline") end
local function task(cmd)
  local n = #launches
  vim.cmd(cmd)
  wait(function() return #launches == n + 1 end)
  local argv = launches[#launches]
  local start = vim.fn.index(argv, "/bin/sh") + 1
  assert(start > 0)
  return argv, system(vim.list_slice(argv, start), { text = true }):wait()
end

vim.env.REX_BLOCK, vim.env.KITTY_WINDOW_ID, vim.env.KITTY_LISTEN_ON = "block:test", "17", "unix:/test/socket"
vim.env.PATH = "/nonexistent"
just_error("Just check", "just executable not found")
vim.env.PATH = path
assert(vim.fn.executable("just") == 1, "tests/tasks.lua needs just (included in the nv launcher)")
just_error("Just", "no justfile found from " .. sub)
just_error("Just -f missing check", "missing")
just_error("Just --justfile", "expected a path")
vim.fn.writefile({ "broken" }, dir .. "/justfile")
just_error("Just check", "expected")
vim.fn.writefile({ "check:", "    @echo project" }, dir .. "/justfile")
vim.fn.writefile({ "other:", "    @echo alternate" }, sub .. "/alt file")
assert(vim.deep_equal(complete("Just "), { "check" }))
assert(vim.deep_equal(complete("Just ch"), { "check" }))
assert(vim.deep_equal(complete("Just -f "), { [[alt\ file]] }))
assert(vim.deep_equal(complete([[Just --justfile alt\ file ]]), { "other" }))
local argv, result = task("Just")
assert(result.code == 0 and result.stdout:find("project", 1, true), vim.inspect(result))
assert(vim.deep_equal(vim.list_slice(argv, 1, 15), { "rex", "--autostart=false", "split", "-s", "block:test", "-b",
  "block:test", "--cwd", sub, "--focus=false", "--keep-open", "--shell=none", "--env", "PATH", "--" }))
argv, result = task([[Just -f alt\ file other]])
assert(result.code == 0 and result.stdout:find("alternate", 1, true))
argv, result = task([[Task printf %s a\ b;$(false)|*]])
assert(result.code == 0 and result.stdout == "a b;$(false)|*\n[exit 0]\n", vim.inspect(result))
vim.env.REX_BLOCK = nil
argv, result = task("Task false")
assert(result.code == 1 and result.stdout:find("[exit 1]", 1, true))
assert(vim.deep_equal(vim.list_slice(argv, 1, 18), { "kitten", "@", "--to", "unix:/test/socket", "launch", "--match",
  "window_id:17", "--next-to", "id:17", "--location=vsplit", "--keep-focus", "--hold", "--cwd", sub, "--env",
  "PATH=" .. path, "--", "/bin/sh" }))
vim.env.KITTY_LISTEN_ON = "tcp:other:1234"
just_error("Task true", "open nv in Rex or a local Kitty pane")
vim.cmd.tabclose()
vim.fn.delete(dir, "rf")
vim.system, vim.notify = system, notify
vim.env.REX_BLOCK, vim.env.KITTY_WINDOW_ID, vim.env.KITTY_LISTEN_ON = rex, kitty, socket
print("Task and Just checks passed")
