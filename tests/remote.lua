-- Run via tests/remote.sh (offline) or tests/config.sh. Never contact an SSH host.
local original_config, original_path = vim.env.XDG_CONFIG_HOME, vim.env.PATH
local system, notify = vim.system, vim.notify
local tmp = vim.fn.tempname()
assert(vim.uv.fs_mkdir(tmp, 448))
local ssh = tmp .. "/ssh"
vim.fn.writefile({ "#!/bin/sh", 'IFS= read -r code || exit 99',
  'printf "%s\\n" "specific SSH diagnostic" >&2', 'exit "$code"' }, ssh)
assert(vim.uv.fs_chmod(ssh, 448))
vim.env.XDG_CONFIG_HOME = tmp
vim.env.PATH = tmp .. ":" .. original_path

-- Exercise the directory checks against a private fixture, not the user's /tmp sockets.
local socket_dir = "/tmp/nv-remote-" .. vim.uv.getuid()
local mkdir, lstat = vim.uv.fs_mkdir, vim.uv.fs_lstat
vim.uv.fs_mkdir = function(path, mode, ...)
  return mkdir(path == socket_dir and tmp .. "/s" or path, mode, ...)
end
vim.uv.fs_lstat = function(path, ...)
  if vim.startswith(path, socket_dir) then path = tmp .. "/s" .. path:sub(#socket_dir + 1) end
  return lstat(path, ...)
end

local path = tmp .. "/nv-remotes.json"
local p = { host = "example.invalid", service = "nv-a.service", socket = "/run/user/1000/nv-a/editor.sock" }
local notices, calls, stages = {}, {}, {}
local hold_exit, short_timeout, spawn_error, at_handoff
local list_uis = vim.api.nvim_list_uis
local ui_a, ui_b = { chan = 101 }, { chan = 102 }
local uis = { ui_a }
vim.api.nvim_list_uis = function() return vim.deepcopy(uis) end
vim.notify = function(msg, level)
  assert(not vim.in_fast_event())
  notices[#notices + 1] = { msg = msg, level = level }
end
vim.system = function(argv, opts, callback)
  assert(argv[1] == "ssh" and vim.fn.exepath("ssh") == ssh and type(callback) == "function")
  local forward = vim.list_contains(argv, "forward")
  assert(opts.text and opts.timeout == (forward and 10000 or 110000))
  local call = { argv = argv, forward = forward, delayed_exit = hold_exit and callback }
  calls[#calls + 1] = call
  if spawn_error then error("synthetic spawn error") end
  -- A real child waits for the test to release it, or for Task:close() to stop it.
  call.child = system(vim.list_extend({ ssh }, argv, 2), { text = true, stdin = true, timeout = short_timeout or opts.timeout }, function(result)
    call.result = result
    if not call.delayed_exit then callback(result) end
  end)
  return call.child
end
local progress = vim.api.nvim_create_autocmd("Progress", { pattern = "nv-remote", callback = function(ev)
  assert(not vim.in_fast_event())
  stages[#stages + 1] = ev.data
  if at_handoff and ev.data.text[1]:find("requesting native :connect", 1, true) then at_handoff() end
end })

local function wait_for(predicate, desc)
  assert(vim.wait(4000, function() return not not predicate() end, 5), desc)
end
local function notice(want, level)
  local n = notices[#notices]
  assert(n and n.msg:find(want, 1, true) and n.level == level, vim.inspect(notices))
end
local function invalid(name, want)
  local count = #notices
  if name then vim.cmd.Remote(name) else vim.cmd.Remote() end
  assert(#notices == count + 1)
  notice(want, vim.log.levels.ERROR)
end
local function finished()
  local count = #stages
  return function(text, status)
    wait_for(function() return #stages > count and stages[#stages].status ~= "running" end, "setup did not finish: " .. text)
    assert(stages[#stages].text[1] == text and stages[#stages].status == status, vim.inspect(stages[#stages]))
  end
end
local function start()
  uis = { ui_a } -- A fresh local client for each attempt, including after a handoff.
  local i = #calls + 1
  vim.cmd.Remote("a")
  wait_for(function() return calls[i] end, "no service start")
  assert(not calls[i].forward)
  return calls[i], i
end
local function forward()
  local service, i = start()
  service.child:write({ "0" })
  wait_for(function() return calls[i + 1] end, "no socket forward")
  assert(calls[i + 1].forward)
  return calls[i + 1]
end

vim.cmd.RemoteCancel()
notice("No pending setup", vim.log.levels.INFO)
invalid("a", "No readable preset file")
vim.fn.writefile({ "{" }, path)
invalid("a", "Invalid JSON")
vim.fn.writefile({ vim.json.encode({ a = p, bad = vim.tbl_extend("force", p, { service = "unit;echo.service" }) }) }, path)
assert(vim.deep_equal(vim.fn.getcompletion("Remote a", "cmdline"), { "a" }))
invalid("absent", "Unknown preset")
invalid("bad", "Expected service")

uis = {}
invalid("a", "Start nv with a UI")
local select = vim.ui.select
local choice
vim.ui.select = function(items, _, callback)
  assert(vim.deep_equal(items, { "a", "bad" }))
  choice = callback
end
uis = { ui_a, ui_b }
invalid(nil, "disconnect extra UIs")
assert(not choice, "do not open the picker with an ambiguous UI")
uis = { ui_a }
vim.cmd.Remote()
assert(choice and #calls == 0)
uis = { ui_b }
choice("a")
notice("initiating UI is no longer the sole attached UI", vim.log.levels.ERROR)
vim.ui.select = select

-- The initiating UI can also change after the command returns but before SSH starts.
uis = { ui_a }
local done = finished()
vim.cmd.Remote("a")
uis = { ui_b }
done("Connection failed", "failed")
notice("initiating UI is no longer the sole attached UI", vim.log.levels.ERROR)
assert(#calls == 0)

done = finished()
local service = start()
assert(service.argv[#service.argv] == p.service)
assert(service.argv[#service.argv - 2]:find('exec systemctl --user start "$1"', 1, true))
service.child:write({ "255" })
done("Connection failed", "failed")
notice("exit 255): specific SSH diagnostic", vim.log.levels.ERROR)

done = finished()
local fwd = forward()
assert(fwd.argv[#fwd.argv] == p.host and fwd.argv[#fwd.argv - 2]:sub(-#p.socket - 1) == ":" .. p.socket)
fwd.child:write({ "255" })
done("Connection failed", "failed")
notice("SSH socket forwarding (exit 255)", vim.log.levels.ERROR)

done = finished()
short_timeout = 100
service = start()
done("Connection failed", "failed")
assert(service.result.code == 124)
notice("timed out", vim.log.levels.ERROR)
short_timeout = nil

done = finished()
spawn_error = true
start()
done("Connection failed", "failed")
notice("could not run ssh", vim.log.levels.ERROR)
spawn_error = false

-- Stub the RPC peer and observe every native handoff request without moving the test UI.
local sockconnect, rpc, close, cmd = vim.fn.sockconnect, vim.rpcrequest, vim.fn.chanclose, vim.cmd.connect
local probes, rpc_calls, connect_calls, open = 0, 0, 0, {}
local probed, probe, reply, native
vim.fn.sockconnect = function(mode, sock, opts)
  assert(not vim.in_fast_event() and mode == "pipe" and opts.rpc and opts.trust == false)
  probes, probed = probes + 1, sock
  local chan = probe and probe() or 9000 + probes
  if chan ~= 0 then open[chan] = true end
  return chan
end
vim.rpcrequest = function(chan, opts, method, expr)
  assert(open[chan] and opts.timeout > 0 and opts.timeout <= 1000 and method == "nvim_eval" and expr == "getpid()")
  rpc_calls = rpc_calls + 1
  if reply then return reply(opts.timeout) end
  return 456
end
vim.fn.chanclose = function(chan)
  assert(open[chan])
  open[chan] = nil
end
vim.cmd.connect = function(opts)
  assert(not vim.in_fast_event() and opts.args[1] == probed and opts.magic.file == false and not opts.bang)
  assert(not next(open), "close all probes before native handoff")
  assert(#uis == 1 and uis[1].chan == ui_a.chan, "native :connect must start with the initiating UI alone")
  connect_calls = connect_calls + 1
  if native then return native() end
  uis = {} -- The initiating UI detached. This does not model attachment to the destination.
end

-- Keep a real SSH child gated while issuing other editor commands. Cancel it, then
-- deliver a stale success callback while a retry owns the single-flight slot.
local previous_buf = vim.api.nvim_get_current_buf()
local buf = vim.api.nvim_create_buf(false, false)
vim.bo[buf].swapfile = false
vim.api.nvim_set_current_buf(buf)
done = finished()
hold_exit = true
local old, i = start()
hold_exit = false
assert(not old.result and connect_calls == 0, ":Remote returned before the child could exit")
vim.cmd.normal({ args = { "ilocal edit" }, bang = true })
assert(vim.bo[buf].modified and vim.api.nvim_get_current_line() == "local edit")
vim.cmd.Remote("a")
notice("wait or use :RemoteCancel", vim.log.levels.WARN)
assert(#calls == i)
vim.cmd.RemoteCancel()
notice("Setup cancelled", vim.log.levels.INFO)
vim.cmd.Remote("a")
notice("Cancellation cleanup in progress", vim.log.levels.WARN)
assert(#calls == i)
done("Setup cancelled", "failed")
assert(old.result and old.result.signal ~= 0 and #calls == i and connect_calls == 0)

done = finished()
local retry = start()
local delivered
local timer = assert(vim.uv.new_timer())
timer:start(0, 0, function()
  timer:close()
  old.delayed_exit({ code = 0, signal = 0 })
  vim.schedule(function() delivered = true end)
end)
wait_for(function() return delivered end, "stale callback not delivered")
vim.cmd.Remote("a")
notice("wait or use :RemoteCancel", vim.log.levels.WARN)
assert(#calls == i + 1 and connect_calls == 0 and probes == 0)
retry.child:write({ "0" })
wait_for(function() return calls[i + 2] end, "retry did not forward")

-- A missing socket and a timed-out request both retry. The early probe has a
-- full one-second RPC timeout (not a latency cutoff at the 200ms retry interval).
probe = function() return probes == 1 and 0 or 9000 + probes end
reply = function(timeout)
  assert(timeout == 1000)
  if rpc_calls == 1 then error("synthetic RPC timeout") end
  return 456
end
calls[i + 2].child:write({ "0" })
done("Attach requested", "success")
assert(probes == 3 and rpc_calls == 2 and connect_calls == 1 and #uis == 0 and not next(open))
assert(vim.bo[buf].modified and vim.api.nvim_get_current_line() == "local edit")
probe = nil

-- Cancel while sleeping between readiness attempts. The cancelled timer may
-- not probe or hand off again, even after its original wake-up time.
done = finished()
local before = probes
reply = function() error("not ready") end
forward().child:write({ "0" })
wait_for(function() return probes > before end, "expected first readiness probe")
vim.cmd.RemoteCancel()
done("Setup cancelled", "failed")
local tick
vim.defer_fn(function() tick = true end, 225)
wait_for(function() return tick end, "retry interval did not elapse")
assert(probes == before + 1 and connect_calls == 1 and not next(open))

-- Simulate elapsed monotonic time; exercise a shortened last RPC timeout
-- and a readiness deadline without waiting ten seconds.
done = finished()
local hrtime = vim.uv.hrtime
local now = hrtime()
vim.uv.hrtime = function() return now end
probe = function() now = now + 9750 * 1e6; return 9000 + probes end
reply = function(timeout)
  assert(timeout == 250)
  now = now + timeout * 1e6
  error("final RPC timeout")
end
before = probes
forward().child:write({ "0" })
done("Connection failed", "failed")
notice("Editor not reachable", vim.log.levels.ERROR)
assert(probes == before + 1 and connect_calls == 1 and not next(open))
vim.uv.hrtime, probe, reply = hrtime, nil, nil

-- Replace the initiating UI while the SSH forward is gated. Its successful exit
-- and a valid RPC reply must not send :connect to the replacement.
done = finished()
fwd = forward()
assert(not fwd.result)
uis = { ui_b }
fwd.child:write({ "0" })
done("Connection failed", "failed")
notice("initiating UI is no longer the sole attached UI", vim.log.levels.ERROR)
assert(connect_calls == 1 and not next(open))

-- Progress hooks run before the final guard and can make the current UI ambiguous.
done = finished()
at_handoff = function() uis = { ui_a, ui_b } end
forward().child:write({ "0" })
done("Connection failed", "failed")
notice("initiating UI is no longer the sole attached UI", vim.log.levels.ERROR)
assert(connect_calls == 1 and not next(open))

-- Revoke authority from a progress callback immediately before native :connect.
done = finished()
at_handoff = function() vim.cmd.RemoteCancel() end
forward().child:write({ "0" })
done("Setup cancelled", "failed")
assert(connect_calls == 1 and not next(open))
at_handoff = nil

done = finished()
native = function() error("native attach refused") end
forward().child:write({ "0" })
done("Connection failed", "failed")
notice("Native :connect refused", vim.log.levels.ERROR)

-- A native confirmation can be declined without an error. Even if another UI
-- joined and left inside :connect, the initiating channel is still attached.
done = finished()
native = function()
  uis = { ui_a, ui_b }
  table.remove(uis, 2)
end
forward().child:write({ "0" })
done("Connection failed", "failed")
notice("the initiating UI did not detach", vim.log.levels.ERROR)
assert(connect_calls == 3 and uis[1].chan == ui_a.chan)
assert(vim.bo[buf].modified and vim.api.nvim_get_current_line() == "local edit")

vim.api.nvim_list_uis = list_uis
vim.cmd.connect, vim.fn.sockconnect, vim.rpcrequest, vim.fn.chanclose = cmd, sockconnect, rpc, close
local log = table.concat(vim.fn.readfile(vim.fn.stdpath("log") .. "/nv-remote.log"), "\n")
for _, message in ipairs({ "Unknown preset", "specific SSH diagnostic", p.host, p.service, p.socket, "remote PID 456",
  "Editor not reachable", "final RPC timeout", "native attach refused", "Setup cancelled",
  "initiating UI is no longer the sole attached UI", "the initiating UI did not detach" }) do
  assert(log:find(message, 1, true), message)
end
vim.api.nvim_del_autocmd(progress)
vim.api.nvim_set_current_buf(previous_buf)
vim.api.nvim_buf_delete(buf, { force = true })
vim.system, vim.notify = system, notify
vim.uv.fs_mkdir, vim.uv.fs_lstat = mkdir, lstat
vim.env.XDG_CONFIG_HOME, vim.env.PATH = original_config, original_path
vim.fn.delete(tmp, "rf")
print("Remote editor checks passed")
