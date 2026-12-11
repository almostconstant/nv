-- Run with the isolated XDG config in tests/config.sh. Never contact an SSH host.
local original_config, system, notify = vim.env.XDG_CONFIG_HOME, vim.system, vim.notify
local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp, "p", 448)
vim.env.XDG_CONFIG_HOME = tmp
local path = tmp .. "/nv-remotes.json"
local p = { host = "example.invalid", service = "nv-a.service", socket = "/run/user/1000/nv-a/editor.sock" }
local errors, calls, fail_at = {}, {}, 1
vim.notify = function(msg) errors[#errors + 1] = msg end
vim.system = function(argv, opts)
  assert(argv[1] == "ssh" and opts.timeout > 0)
  calls[#calls + 1] = argv
  return { wait = function() return { code = #calls == fail_at and 255 or 0, stderr = "specific SSH diagnostic" } end }
end
local function failed(name, want)
  local count = #errors
  vim.cmd.Remote(name)
  assert(#errors == count + 1 and errors[#errors]:find(want, 1, true), vim.inspect(errors))
end
failed("a", "No readable preset file")
vim.fn.writefile({ "{" }, path)
failed("a", "Invalid JSON")
vim.fn.writefile({ vim.json.encode({ a = p, bad = vim.tbl_extend("force", p, { service = "unit;echo.service" }) }) }, path)
assert(vim.deep_equal(vim.fn.getcompletion("Remote a", "cmdline"), { "a" }))
failed("absent", "Unknown preset")
failed("bad", "Expected service")
assert(#calls == 0)
failed("a", "specific SSH diagnostic")
assert(calls[1][#calls[1]] == p.service)
assert(calls[1][#calls[1] - 2]:find('exec systemctl --user start "$1"', 1, true))
calls, fail_at = {}, 2
failed("a", "SSH socket forwarding")
local argv = calls[2]
assert(argv[#argv] == p.host and argv[#argv - 2]:sub(-#p.socket - 1) == ":" .. p.socket)

-- Exercise readiness and handoff without attaching the test runner to another UI.
local sockconnect, rpc, close, cmd = vim.fn.sockconnect, vim.rpcrequest, vim.fn.chanclose, vim.cmd.connect
local probed, attached
vim.fn.sockconnect = function(mode, sock, opts)
  assert(mode == "pipe" and opts.rpc and opts.trust == false)
  probed = sock
  return 9001
end
vim.rpcrequest = function(chan, opts, method, expr)
  assert(chan == 9001 and opts.timeout and method == "nvim_eval" and expr == "getpid()")
  return 456
end
vim.fn.chanclose = function(chan) assert(chan == 9001) end
-- vim.cmd indexes Ex commands lazily, so override just this command.
vim.cmd.connect = function(opts) attached = opts.args[1] end
calls, fail_at = {}, 0
vim.cmd.Remote("a")
assert(#calls == 2 and attached and attached == probed, vim.inspect(errors))
local wait = vim.wait
vim.wait = function() return false, -1 end
attached = nil
failed("a", "Editor not reachable")
assert(not attached)
vim.wait = wait
vim.cmd.connect = function() error("native attach refused") end
failed("a", "native attach refused")
vim.cmd.connect, vim.fn.sockconnect, vim.rpcrequest, vim.fn.chanclose = cmd, sockconnect, rpc, close
local log = table.concat(vim.fn.readfile(vim.fn.stdpath("log") .. "/nv-remote.log"), "\n")
for _, message in ipairs({ "Unknown preset", "specific SSH diagnostic", p.host, p.service, p.socket, "remote PID 456", "Editor not reachable", "native attach refused" }) do
  assert(log:find(message, 1, true), message)
end
vim.system, vim.notify, vim.env.XDG_CONFIG_HOME = system, notify, original_config
vim.fn.delete(tmp, "rf")
print("Remote editor checks passed")
