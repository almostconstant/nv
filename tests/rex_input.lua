local home = vim.env.HOME
local run = vim.async.run
local receiver = [[
import os, sys, tty
tty.setraw(0)
with open(sys.argv[1], "wb", buffering=0) as log:
    if sys.argv[1] == "enhanced":
        os.write(1, b"\x1b[?2004h\x1b[>11u")
    os.write(1, b"READY")
    while data := os.read(0, 4096):
        log.write(data)
]]

local function bytes(name)
	local file = assert(io.open(home .. "/" .. name, "rb"))
	local data = file:read("*a")
	file:close()
	return data
end

return function(r, s, other, nonterminal, api, view, until_true, check, get, close, pause)
	local function ok(method, ...) return get(run(method, r, ...):wait(4000)) end
	local function spawn(name)
		local block = ok(r.spawn, { in_session = s }, {
			argv = { "python3", "-c", receiver, name }, cwd_hint = home, label = "private label",
		})
		until_true(function() return ok(r.capture, block, { max_bytes = 16 }).text == "READY" end)
		return block
	end
	local sibling, plain, enhanced = spawn("sibling"), spawn("plain"), spawn("enhanced")
	local before = view(s)
	local raw, paste = "é🌙\t\n'\"\\\027", "paste\nline"
	local ctrl = { mods = "ctrl", unshifted_codepoint = 99 }
	-- API 31 can acknowledge an unknown name without producing any bytes.
	ok(r.send_key, plain, "not_a_key", { mods = "bogus", ignored = true })
	for _, block in ipairs({ plain, enhanced }) do
		ok(r.send, block, raw)
		ok(r.paste, block, paste)
		ok(r.send_key, block, "enter")
		ok(r.send_key, block, "key_c", ctrl)
		ok(r.send, block, "!")
	end
	until_true(function() return bytes("enhanced"):sub(-1) == "!" and bytes("plain"):sub(-1) == "!" end)
	local press = "\27[13u"
	local expected = raw .. "\27[200~" .. paste .. "\27[201~" .. press .. "\27[13;1:3u\27[99;5u\27[99;5:3u!"
	assert(bytes("plain") == raw .. "paste\rline\r\003!")
	assert(bytes("enhanced") == expected and bytes("sibling") == "")
	assert(before.active_window_id == before.windows[1].window_id and before.windows[1].focused_block_id == sibling.id)
	assert(vim.deep_equal(view(s), before))
	print("raw, paste, Enter and Ctrl+C bytes passed in ordinary and enhanced modes")

	local foreign = get(run(require("nv.rex").connect):wait())
	local methods = { r.send, r.paste, r.send_key }
	for _, method in ipairs(methods) do
		assert(not check("unsupported", run(method, r, nonterminal, "enter"):wait()).outcome_unknown)
	end
	local system, notify = vim.system, vim.notify
	local calls, logs = 0, {}
	vim.notify = function(msg) table.insert(logs, msg) end
	vim.system = function() calls = calls + 1; error("unexpected dispatch") end
	for _, method in ipairs(methods) do
		check("invalid_argument", run(method, foreign, enhanced, "enter"):wait())
		check("invalid_argument", run(method, r, s, "enter"):wait())
		for _, bad in ipairs({ "", false, 1, {}, "private\0", "\255", "\192\128", "\237\160\128" }) do
			check("invalid_argument", run(method, r, enhanced, bad):wait())
		end
	end
	for _, opts in ipairs({ false, "private", { mods = true }, { mods = "private\0" } }) do
		check("invalid_argument", run(r.send_key, r, enhanced, "enter", opts):wait())
	end
	for _, cp in ipairs({ false, "99", -1, 0.5, 0xd800, 0xdfff, 0x110000, math.huge, 0/0 }) do
		check("invalid_argument", run(r.send_key, r, enhanced, "key_c", { unshifted_codepoint = cp }):wait())
	end
	check("invalid_argument", run(r.send_key, r, enhanced, " \t\n"):wait())
	assert(calls == 0)

	-- Replace only the helper reply. Neither a short count nor a lost reply permits a retry.
	local function fault(method, stdout, kind, unknown)
		calls = 0
		vim.system = function(cmd, opts, cb)
			calls = calls + 1
			assert(not table.concat(cmd, " "):find("private") and opts.stdin:find("private"))
			local input = vim.json.decode(opts.stdin)
			assert(input.instance == r.instance and input.params.session_id == s.id and input.params.block_id == enhanced.id)
			vim.schedule(function()
				cb({ code = stdout and 0 or 1, signal = 0, stdout = stdout or "", stderr = "private diagnostic" })
			end)
		end
		local err = check(kind, run(method, r, enhanced, "private"):wait(3000))
		assert(calls == 1 and not vim.inspect(err):find("private") and (err.outcome_unknown or false) == unknown)
		assert(not err.message:find("press"))
	end
	for _, method in ipairs(methods) do
		fault(method, nil, "disconnected", true)
		fault(method, "private invalid JSON", "protocol", true)
		fault(method, '{"value":false}', "protocol", true)
		fault(method, '{"error":"bad_request","sent":true}', "invalid_argument", false)
	end
	for _, count in ipairs({ 1, 8, "7" }) do
		fault(r.send, vim.json.encode({ value = { bytes_written = count } }), "protocol", true)
	end
	fault(r.send, '{"value":{}}', "protocol", true)
	fault(r.paste, '{"value":[]}', "protocol", true)
	fault(r.send_key, '{"value":{"private":true}}', "protocol", true)
	fault(r.send_key, '{"error":"bad_request","pressed":true,"sent":false}', "protocol", true)
	vim.system = system

	local dispatch = "local value, why = rex.call"
	local release = 'p.event.payload.action = "release"'
	local function inject(point, code, kind, unknown)
		calls = 0
		vim.system = function(cmd, opts, cb)
			calls = calls + 1
			local i = vim.fn.index(cmd, "-e") + 2
			local n
			cmd[i], n = cmd[i]:gsub(point, code .. "\n%0")
			assert(n == 1)
			return system(cmd, opts, cb)
		end
		local err = check(kind, run(r.send_key, r, enhanced, "enter"):wait(4000))
		assert(calls == 1 and (err.outcome_unknown or false) == unknown)
		assert(not err.message:find("press") and not vim.inspect(err):find("private"))
		vim.system = system
	end
	inject("if type%(info%)", "info.block.creator_name = nil", "protocol", false)
	-- Force a real validation error, then corrupt a press acknowledgement before release.
	inject(dispatch, 'p.event.type = "invalid"', "invalid_argument", false)
	inject('if p.event and', 'value = {unexpected=true}', "protocol", true)
	-- Lose the entire helper response on either side of the press acknowledgement.
	for _, point in ipairs({ dispatch, release }) do
		inject(point, 'error("private diagnostics")', "disconnected", true)
	end
	expected = expected .. press .. press
	assert(#logs == 0 and not vim.api.nvim_exec2("messages", { output = true }).output:find("private"))
	vim.notify = notify
	print("input validation, privacy, short writes, malformed and lost replies passed")

	local win = vim.iter(ok(r.blocks, s)):find(function(item) return item.ref == enhanced end).window
	local function move(from, to)
		api("session.transfer_window", { session_id = from.id, to_session_id = to.id, window_id = win.id })
	end
	for _, method in ipairs(methods) do
		local finish = pause(dispatch, method, r, enhanced, "enter")
		move(s, other)
		assert(not check("stale_target", finish()).outcome_unknown)
		move(other, s)
	end
	local finish = pause(release, r.send_key, r, enhanced, "enter")
	expected = expected .. press
	until_true(function() return bytes("enhanced") == expected end)
	move(s, other)
	local err = check("stale_target", finish())
	assert(err.outcome_unknown and err.message:find("acknowledged the key press"))
	-- A final literal byte in the new session fences all previous input at the PTY.
	local moved = ok(r.resolve, "block", enhanced.id, other)
	ok(r.send, moved, "#")
	until_true(function() return bytes("enhanced"):sub(-1) == "#" end)
	assert(bytes("enhanced") == expected .. "#" and bytes("sibling") == "")
	assert(bytes("plain") == raw .. "paste\rline\r\003!")
	for _, block in ipairs({ sibling, plain, moved }) do close(block) end
	print("all input transfers and acknowledged press before rejected release passed")
end
