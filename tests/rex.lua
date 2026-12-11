local root, home = vim.uv.cwd(), vim.env.HOME
local socket = home .. "/rex.sock"
local endpoint = "unix://" .. socket
assert(home:match("^/tmp/nv%-rex%.%w+$") and endpoint == vim.env.REX_SERVER)
vim.opt.rtp:prepend(root)
local rex = require("nv.rex")
print(vim.version().major .. "." .. vim.version().minor .. "." .. vim.version().patch)
for name, fn in pairs({
	["nv.rex"] = rex.connect, ["nv.rex.cli"] = require("nv.rex.cli").call,
	["nv.rex.pick"] = require("nv.rex.pick").block, ["nv.rex.targets"] = require("nv.rex.targets").set,
	["nv.region"] = require("nv.region").selection,
}) do
	local source = vim.uv.fs_realpath(debug.getinfo(fn, "S").source:sub(2))
	assert(source == root .. "/lua/" .. name:gsub("%.", "/") .. ".lua", source)
	print(source)
end

local server
local run = vim.async.run
local function get(value, err)
	assert(value and not err, vim.inspect(err))
	return value
end

local function check(kind, value, err)
	assert(value == nil and err and err.kind == kind and err.op and err.message, vim.inspect(err))
	return err
end

local function api(method, params)
	local cmd = { "rex", "--autostart=false", "-S", endpoint, "api", "call", method }
	if params then table.insert(cmd, vim.json.encode(params)) end
	local result = vim.system(cmd):wait(5000)
	assert(result.code == 0, result.stderr)
	return vim.json.decode(result.stdout)
end

local function start()
	server = vim.system({ "rex", "server", "run", "--listen", endpoint,
		"--config", vim.env.REX_CONFIG, "--state-dir", home .. "/state" })
	local started = server:wait(5000, function(_, err) return err:find("Rex server ready") ~= nil end)
	assert(not started.code, started.stderr)
	local status = api("server.status")
	local r = get(run(rex.connect):wait(5000))
	assert(status.pid == server.pid and status.instance_id == r.instance and status.api_revision == 31)
	assert(#status.listeners == 1 and status.listeners[1].endpoint == endpoint and r.endpoint == endpoint)
	print("fixture", r.instance)
	return r
end

local function stop()
	server:kill("sigterm")
	assert(server:wait(5000).code == 0)
	server = nil
end

local function absent()
	assert(not vim.uv.fs_stat(socket))
	check("unavailable", run(rex.connect):wait(3000))
	assert(not vim.uv.fs_stat(socket))
end

local function view(s)
	return api("session.view", { session_id = s.id })
end

local function blocks(s)
	return api("session.list_blocks", { session_id = s.id }).blocks
end

local function release(block)
	api("com.superlogical.terminal.write", {
		session_id = block.session.id, block_id = block.id, args = { data = "\r" },
	})
end

local function close(block)
	api("block.close", { session_id = block.session.id, block_id = block.id })
end

local function until_true(predicate)
	assert(vim.wait(4000, predicate, 10), "fixture condition not met")
end

local function example(r, s, other)
	local function ok(method, ...) return get(run(method, r, ...):wait(4000)) end
	local function rejects(kind, method, ...) return check(kind, run(method, r, ...):wait(4000)) end
	local anchor = ok(r.spawn, { in_session = s }, { argv = { "/bin/cat" }, label = "anchor" })
	local before, second = view(s), view(other)
	assert(before.active_window_id and #blocks(s) == 1)
	local literal = { "two words", "$HOME", ";echo oops", "", "'quoted'", "a\nb", "*" }
	local argv = { "python3", "-c", [[
import sys, json, os
print("\033]7;file://other.invalid/private/path\007aéz", flush=True)
with open("tmp.json", "w") as f: json.dump(sys.orig_argv, f)
os.replace("tmp.json", "literal.json")
input()
sys.exit(7)
]] }
	local task = ok(r.spawn, { beside = anchor, side = "below" }, {
		argv = vim.list_extend(argv, literal), cwd_hint = home, label = "Anchor", focus = false, keep_open = true,
	})
	until_true(function() return vim.fn.filereadable(home .. "/literal.json") == 1 end)
	local observed = blocks(s)
	local after = view(s)
	assert(#observed == 2 and vim.iter(observed):any(function(b) return b.block_id == task.id end))
	assert(after.active_window_id == before.active_window_id and after.windows[1].focused_block_id == anchor.id)
	assert(vim.deep_equal(second, view(other)))
	local actual = vim.json.decode(vim.fn.readfile(home .. "/literal.json")[1])
	assert(actual[1] == argv[1] or actual[1] == vim.fn.exepath(argv[1]))
	assert(vim.deep_equal(vim.list_slice(actual, 2), vim.list_slice(argv, 2)))
	local win = ok(r.view, s).windows[1]
	assert(win.focused_block == anchor and win.layers[1].layout.after.block == task)
	assert(ok(r.resolve, "window", win.ref.id, s) == win.ref)
	assert(ok(r.resolve, "block", task.id, s) == task)
	assert(#rejects("ambiguous", r.resolve, "block", "anchor", s).candidates == 2)
	rejects("not_found", r.resolve, "window", "1", s)
	api("session.set_window_label", { session_id = s.id, window_id = win.ref.id, label = "2" })
	assert(ok(r.resolve, "window", "2", s) == win.ref)
	api("session.set_window_label", { session_id = s.id, window_id = win.ref.id, label = "block:literal" })
	rejects("not_found", r.resolve, "window", "block:literal", s)
	rejects("not_found", r.resolve, "block", task.id:sub(-8), s)
	rejects("invalid_argument", r.resolve, "block", "anchor")
	rejects("invalid_argument", r.resolve, "session", " ", s)
	rejects("invalid_argument", r.view, anchor)
	local another = get(run(rex.connect):wait())
	rejects("invalid_argument", r.view, get(run(another.sessions, another):wait())[1].ref)
	rejects("no_inherited_block", r.inherited_block)
	vim.env.REX_BLOCK = task.id
	assert(ok(r.inherited_block) == task)
	vim.env.REX_BLOCK = nil

	rejects("invalid_argument", r.capture, task, { max_bytes = 0 })
	rejects("invalid_argument", r.inspect, task, { "resume" })
	rejects("invalid_argument", r.spawn, { in_session = s, beside = anchor }, { argv = { "x" } })
	rejects("invalid_argument", r.spawn, { in_session = s }, { argv = { "x", 1 } })
	rejects("invalid_argument", r.spawn, { in_session = s }, { argv = { "x", "\255" } })
	local info = ok(r.inspect, task, {
		"description", "cwd", "title", "process", "last_exit", "size", "modes", "status", "ports",
	})
	local v = info.values
	assert(info.unavailable.last_exit == "unreported" and v.description.label == "Anchor")
	assert(v.cwd.value == "file://other.invalid/private/path" and vim.uv.cwd() == root, vim.inspect(v.cwd))
	assert(v.size.columns > 0 and v.modes.screen == "primary" and v.title.value == "")
	assert(not v.process.child.argv0 and v.process.child.pid and #v.status == 0)
	assert(info.unavailable.ports == "unsupported" or type(v.ports.partial) == "boolean")
	local prefix = ok(r.capture, task, { max_bytes = 2 })
	assert(prefix.text == "a" and prefix.truncated, vim.inspect(prefix))

	local cancelled = run(r.wait, r, task, { timeout_ms = 5000 })
	assert(cancelled:status() == "awaiting")
	cancelled:close()
	local success, why = cancelled:pwait(3000)
	assert(not success and why == "closed", tostring(why))
	rejects("timeout", r.wait, task, { timeout_ms = 100 })
	local pending = run(function()
		local exit = get(r:wait(task, { timeout_ms = 4000 }))
		assert(vim.api.nvim_get_current_buf())
		return exit
	end)
	local ran = false
	vim.schedule(function() ran = not pending:completed() end)
	until_true(function() return ran end)
	release(task)
	assert(get(pending:wait(5000)).exit_code == 7)
	assert(ok(r.wait, task, { timeout_ms = 2000 }).exit_code == 7)
	assert(ok(r.inspect, task, { "last_exit" }).values.last_exit.exit_code == 7)
	assert(ok(r.focus, task) and view(s).windows[1].focused_block_id == task.id)
	assert(ok(r.focus, win.ref))
	vim.fn.writefile({ "touch '" .. home .. "/login'" }, home .. "/.profile")
	local signalled = ok(r.spawn, { in_session = s }, {
		argv = { "/bin/sh", "-c", [[test "$0" = /bin/sh || exit 1; kill -TERM $$]] }, keep_open = true,
	})
	assert(ok(r.wait, signalled, { timeout_ms = 2000 }).no_exit_code)
	assert(not vim.uv.fs_stat(home .. "/login"))
	close(signalled)
	print("spawn, lookup, reads, focus and wait passed")
	return anchor, task, win.ref
end

local function watches(r, s)
	local cli = require("nv.rex.cli")
	local original = cli.listen
	local function spawn(label)
		return get(run(r.spawn, r, { in_session = s }, {
			argv = { "python3", "-c", "input(); exit(7)" }, label = label, keep_open = true,
		}):wait())
	end
	local b, sibling = spawn("watched"), spawn("sibling")
	local called, attached = false, false
	local function unexpected() called = true end
	local names = { "terminal.child_exited", "block_closed" }
	check("invalid_argument", run(r.watch, r, b, { "session_view_changed" }, unexpected, unexpected):wait())

	-- Withhold the startup handshake after the real CLI has attached.
	local function attached_clients()
		return api("client.list", { session_id = s.id }).clients
	end
	local before = attached_clients()
	local pid
	cli.listen = function(handle, target, events, waiting, receive)
		local process = original(handle, target, events, waiting, function(item, reason)
			if item and item.ready then attached = true else receive(item, reason) end
		end)
		pid = process.pid
		return process
	end
	local cancelled = run(r.watch, r, b, names, unexpected, unexpected)
	cli.listen = original
	until_true(function() return attached end)
	assert(#attached_clients() == #before + 1)
	cancelled:close()
	local ok, err = cancelled:pwait(3000)
	assert(not ok and err == "closed" and not vim.uv.kill(pid, 0))
	assert(#attached_clients() == #before, vim.inspect(attached_clients()))

	-- Observe the exact moment the transport has handed block_closed to the
	-- subscription, independently of the intentionally suspended callback.
	local queued, resume, finished, calls, reasons = false, nil, false, {}, {}
	cli.listen = function(handle, target, events, waiting, receive)
		return original(handle, target, events, waiting, function(item, reason)
			receive(item, reason)
			if item and item.name == "block_closed" then queued = true end
		end)
	end
	local creator = run(r.watch, r, b, names, function(event)
		table.insert(calls, event)
		assert(get(r:inspect(b, { "description" })).block == b)
		vim.async.await(function(done) resume = done end)
		finished = true
	end, function(reason)
		assert(finished)
		table.insert(reasons, reason)
	end)
	cli.listen = original
	local sub = get(creator:wait(3000))
	assert(creator:completed())
	local sibling_gone
	local session_sub = get(run(r.watch, r, s, { "block_closed" }, function(ev)
		if ev.block == sibling then sibling_gone = true end
	end, function() end):wait())
	close(sibling)
	until_true(function() return sibling_gone end)
	release(b)
	until_true(function() return resume end)
	assert(#calls == 1 and calls[1].block == b and calls[1].session == s and calls[1].data.exit_code == 7)
	close(b)
	until_true(function() return queued end)
	sub:close()
	sub:close()
	assert(#reasons == 0)
	resume()
	until_true(function() return #reasons ~= 0 end)
	session_sub:close()
	assert(#calls == 1 and vim.deep_equal(reasons, { "closed" }) and not called)
	check("stale_target", run(r.watch, r, b, names, unexpected, unexpected):wait())

	local next_block, order = spawn("gone"), {}
	get(run(r.watch, r, next_block, names, function(ev)
		table.insert(order, ev.name)
	end, function(reason) table.insert(order, reason) end):wait())
	close(next_block)
	until_true(function() return #order == 2 end)
	assert(vim.deep_equal(order, { "block_closed", "target_gone" }) and not called, vim.inspect(order))
	local reason
	get(run(r.watch, r, s, { "session_view_changed" }, function(ev)
		assert(ev.data.revision)
		error("test failure")
	end, function(why) reason = why end):wait())
	local trigger = spawn("trigger")
	until_true(function() return reason end)
	assert(reason == "callback_error")
	close(trigger)
	print("watch startup cancellation, scope, serialization and close passed")
end

-- Pause the real CLI at a specific point on its existing connection.
local function pause(pattern, method, ...)
	vim.fn.delete(home .. "/paused")
	vim.fn.delete(home .. "/continue")
	local system, calls = vim.system, 0
	local gate = [[
assert(io.open(os.getenv("HOME") .. "/paused", "w")):close()
local deadline = os.time() + 10
while not io.open(os.getenv("HOME") .. "/continue", "r") do
	assert(os.time() < deadline)
	rex.sleep(0.01)
end
]]
	vim.system = function(cmd, opts, cb)
		for i, arg in ipairs(cmd) do
			if arg == "-e" then
				calls = calls + 1
				local n
				cmd[i + 1], n = cmd[i + 1]:gsub(pattern, gate .. "%0")
				assert(n == 1)
			end
		end
		return system(cmd, opts, cb)
	end
	local attempt = run(method, ...)
	until_true(function() return vim.uv.fs_stat(home .. "/paused") ~= nil end)
	return function()
		vim.fn.writefile({}, home .. "/continue")
		local value, err = attempt:wait(4000)
		vim.system = system
		assert(calls == 1)
		return value, err
	end
end

local function transfer(r, from, to, window, block)
	local finish = pause("local value, why = rex.call", r.spawn, r, { beside = block, side = "left" }, {
		argv = { "/bin/cat" }, keep_open = true, focus = true,
	})
	api("session.transfer_window", { session_id = from.id, to_session_id = to.id, window_id = window.id })
	local a, b = view(from), view(to)
	local left, right = blocks(from), blocks(to)
	assert(not check("stale_target", finish()).outcome_unknown)
	check("stale_target", run(r.focus, r, window):wait())
	check("stale_target", run(r.focus, r, block):wait())
	check("stale_target", run(r.inspect, r, block, {}):wait())
	assert(vim.deep_equal(a, view(from)) and vim.deep_equal(b, view(to)))
	assert(vim.deep_equal(left, blocks(from)) and vim.deep_equal(right, blocks(to)))
	local moved = get(run(r.resolve, r, "block", block.id, to):wait())
	assert(block.session == from and moved.session == to and moved ~= block)
	print("transfer between attachment and mutation passed")
	return moved
end

local function lose_reply(r, s)
	local before = #blocks(s)
	local system = vim.system
	vim.system = function(cmd, opts, cb)
		for i, arg in ipairs(cmd) do
			if arg == "-e" then
				cmd[i + 1] = cmd[i + 1]:gsub("emit%(%{value=value%}%)", 'error("private diagnostics")')
			end
		end
		return system(cmd, opts, cb)
	end
	local task = run(r.spawn, r, { in_session = s }, { argv = { "/bin/echo", "private argument" }, keep_open = true })
	vim.system = system
	local err = check("disconnected", task:wait(3000))
	assert(err.outcome_unknown and not vim.inspect(err):find("private"))
	assert(#blocks(s) == before + 1)
	print("lost spawn reply passed")
end

local function restart(r, s, block)
	local disconnected
	get(run(r.watch, r, s, { "block_closed" }, function() end, function(reason) disconnected = reason end):wait())
	stop()
	until_true(function() return disconnected end)
	assert(disconnected == "disconnected", disconnected)
	absent()
	local replacement = start()
	assert(replacement.instance ~= r.instance)
	local restored = get(run(replacement.resolve, replacement, "session", s.id):wait())
	assert(restored.id == s.id)
	assert(get(run(replacement.resolve, replacement, "block", block.id, restored):wait()).id == block.id)
	local before = view(restored)
	for _, method in ipairs({ r.send, r.paste, r.send_key }) do
		assert(not check("stale_target", run(method, r, block, "enter"):wait()).outcome_unknown)
	end
	local err = check("stale_target", run(r.spawn, r, { in_session = s }, { argv = { "/bin/cat" } }):wait())
	assert(not err.outcome_unknown and vim.deep_equal(before, view(restored)))
	check("stale_target", run(r.sessions, r):wait())
	print("replacement rejected with restored IDs", restored.id, block.id)
end

local function test()
	local version = vim.system({ "rex", "version" }):wait().stdout
	assert(version:match("^rex 1%.0%.1") and version:find("revision 31"), version)
	print(version)
	absent()
	local r = start()
	assert(#get(run(r.sessions, r):wait()) == 0)
	api("session.create", { label = "Test" })
	api("session.create", { label = "Other" })
	local s = get(run(r.resolve, r, "session", "test"):wait())
	local other = get(run(r.resolve, r, "session", "Other"):wait())
	assert(#get(run(r.blocks, r, s):wait()) == 0 and #get(run(r.apps, r, s):wait()) == 0)
	assert(#get(run(r.view, r, s):wait()).windows == 0)
	dofile("tests/rex_pick.lua")(r, s, other, api)
	dofile("tests/rex_example.lua")(r, s, until_true, close)
	local test_block = api("session.new_block", { session_id = s.id, flavor = "com.superlogical.onboarding.onboarding" })
	local nonterminal = get(run(r.resolve, r, "block", test_block.block_id, s):wait())
	check("unsupported", run(r.wait, r, nonterminal, { timeout_ms = 2000 }):wait())
	check("unsupported", run(r.capture, r, nonterminal, { max_bytes = 12 }):wait())
	assert(get(run(r.inspect, r, nonterminal, { "cwd" }):wait()).unavailable.cwd == "unsupported")
	dofile("tests/rex_input.lua")(r, s, other, nonterminal, api, view, until_true, check, get, close, pause)
	close(nonterminal)
	local anchor, _, window = example(r, s, other)
	watches(r, s)
	local moved = transfer(r, s, other, window, anchor)
	api("session.detach_block", { session_id = other.id, block_id = moved.id })
	check("conflict", run(r.focus, r, moved):wait())
	check("conflict", run(r.spawn, r, { beside = moved, side = "above" }, { argv = { "true" } }):wait())
	local gone
	get(run(r.watch, r, s, { "block_closed" }, function() end, function(reason) gone = reason end):wait())
	api("session.destroy", { session_id = s.id })
	until_true(function() return gone end)
	assert(gone == "target_gone", gone)
	check("stale_target", run(r.apps, r, s):wait())
	check("stale_target", run(r.resolve, r, "block", "anchor", s):wait())
	lose_reply(r, other)
	restart(r, other, moved)
	r = get(run(rex.connect):wait())
	s = get(run(r.resolve, r, "session", "Other"):wait())
	dofile("tests/rex_actions.lua")(r, s, socket, r.instance)
	print("app actions passed")
	stop()
	absent()
end

local ok, err = xpcall(test, debug.traceback)
if server then server:close(); server:wait(5000) end
assert(ok, err)
