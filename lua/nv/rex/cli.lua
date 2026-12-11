-- Each rex do script uses a single control connection. Never split the instance
-- check and the guarded call across invocations, even at the same socket path.
local M = {}

local messages = {
	invalid_argument = "Check the arguments and use a reference from this connection",
	unavailable = "The local Rex server or selected app is unreachable",
	disconnected = "Lost contact with Rex before receiving a reply",
	stale_target = "The server instance changed or the target left its scope",
	conflict = "The block is detached or the requested layout cannot be created",
	unsupported = "The target does not offer this method or action",
	refused = "The selected client declined the request",
	timeout = "The deadline expired before a result arrived",
	protocol = "Could not interpret the Rex response",
	failed = "Rex could not complete the request",
	ambiguous = "More than one target has that label",
	not_found = "No target matches that name or ID",
	no_inherited_block = "REX_BLOCK does not identify a live block",
}

function M.fail(op, kind, target, uncertain)
	return nil, { op = op, kind = kind, message = messages[kind], target = target,
		outcome_unknown = uncertain or nil }
end

-- Pass data only on stdin. The code and the diagnostics never contain user input.
local guard = [[
local a = rex.args
local function emit(t) print(rex.json.encode(t)) end
local function code(err)
	return err:match(" code=([%w_]+)%)$") or "disconnected"
end
local status, err = rex.call("server.status")
if err then emit({error=code(err)}) return end
if not a.instance then emit({value=status}) return end
if status.instance_id ~= a.instance then emit({error="stale_target"}) return end
]]

local request = guard .. [[
local p = a.params
if p.session_id then
	local _, why = rex.call("session.attach", {session_id=p.session_id})
	if why then emit({error=code(why)}) return end
end
local value, why = rex.call(a.method, p)
if why then
	local reason = code(why)
	-- Rex uses not_found for both a missing block and a live detached one.
	if reason == "not_found" and (a.method == "session.focus_block" or a.method == "session.new_split") then
		local info = rex.call("session.describe_block", {session_id=p.session_id, block_id=p.anchor_id or p.block_id})
		if info and info.block.placement == "detached" then reason = "conflict" end
	end
	emit({error=reason, sent=true})
else
	emit({value=value})
end
]]

local codes = {
	bad_request = "invalid_argument", not_supported = "unsupported", method_not_found = "unsupported",
	session_not_found = "stale_target", not_found = "stale_target", stale_target = "stale_target",
	conflict = "conflict", client_unavailable = "unavailable", disconnected = "disconnected",
	refused = "refused", timeout = "timeout", protocol = "protocol",
}

local control = vim.fs.abspath(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)) .. "/control.py")

local function command(r, script, input, session)
	local app = input.method == "client.perform" or input.method == "client.inspect"
	if app then input.endpoint = r.endpoint or "" end
	input.instance = r.instance
	local ok, json = pcall(vim.json.encode, input)
	if not ok then return end
	-- Rex Lua drops JSON nulls and turns empty arrays into objects.
	if app then return { "python3", "-I", control }, { stdin = json } end
	local argv = { "rex", "--autostart=false" }
	if r.endpoint then vim.list_extend(argv, { "-S", r.endpoint }) end
	vim.list_extend(argv, { "do", "--fail-fast", "-e", script, "--args", "-" })
	if session then vim.list_extend(argv, { "-s", session.id }) end
	local env = { REX_SERVER = "", REX_BLOCK = "", REX_CLIENT = "", REX_SESSION = "" }
	return argv, { stdin = json, env = env }
end

function M.call(r, op, target, method, params)
	local argv, opts = command(r, request, { method = method, params = params or vim.empty_dict() })
	if not argv then return M.fail(op, "invalid_argument", target) end
	local ok, result = vim.async.pawait(3, vim.system, argv, opts)
	vim.async.await(vim.schedule)
	if not ok then return M.fail(op, "unavailable", target) end
	local effect = method == "session.new_window" or method == "session.new_split"
		or method == "session.focus_block" or method == "session.focus_window" or method == "client.perform"
	if result.code ~= 0 or result.signal ~= 0 then
		return M.fail(op, r.instance and "disconnected" or "unavailable", target, effect)
	end
	local parsed, reply = pcall(vim.json.decode, result.stdout)
	if not parsed or type(reply) ~= "table" then return M.fail(op, "protocol", target, effect) end
	if reply.error then
		local kind = codes[reply.error] or "failed"
		local uncertain = kind == "timeout" or kind == "disconnected" or kind == "unavailable"
			or kind == "failed" or kind == "protocol"
		return M.fail(op, kind, target, effect and reply.sent and uncertain)
	end
	if type(reply.value) ~= "table" then return M.fail(op, "protocol", target, effect) end
	return reply.value
end

-- rex.after runs after Rex starts listening. Read the child state there so an
-- exit between attachment and the read is visible in the snapshot or the stream.
local listen = guard .. [[
local function matches(ctx, ev)
	return ctx.session_id == a.session and (not a.block or ev.block_id == a.block)
end
local function finish(t)
	emit(t)
	rex.stop()
end
rex.on("session_destroyed", function(ctx)
	if ctx.session_id == a.session then finish({error="stale_target"}) end
end)
rex.on("block_closed", function(ctx, ev)
	if matches(ctx, ev) then
		emit({name="block_closed", block=ev.block_id})
		if a.block then rex.stop() end
	end
end)
for _, name in ipairs(a.names) do
	if name ~= "block_closed" then
		rex.on(name, function(ctx, ev)
			if matches(ctx, ev) then
				emit({name=name, block=ev.block_id, window=ev.window_id, revision=ev.revision, exit_code=ev.exit_code})
			end
		end)
	end
end
rex.after(0, function()
	local p = {session_id=a.session, block_id=a.block}
	if a.block then
		local method = a.wait and "com.superlogical.terminal.process" or "session.describe_block"
		local v, why = rex.call(method, p)
		if why then finish({error=code(why)}) return end
		if a.wait and v.last_exit then
			finish({name="terminal.child_exited", block=a.block, exit_code=v.last_exit.exit_code})
			return
		end
	end
	emit({ready=true})
end)
]]

function M.listen(r, target, names, waiting, receive)
	local session = target.session or target
	local input = { session = session.id, block = target.session and target.id, names = names, wait = waiting }
	local argv, opts = command(r, listen, input, session)
	local buffer = ""
	local function read(err, data)
		if err then receive(nil, "protocol") end
		if not data then return end
		buffer = buffer .. data
		while true do
			local i = buffer:find("\n", 1, true)
			if not i then return end
			local ok, item = pcall(vim.json.decode, buffer:sub(1, i - 1))
			buffer = buffer:sub(i + 1)
			if not ok or type(item) ~= "table" then
				receive(nil, "protocol")
			elseif item.error then
				local kind = codes[item.error] or "failed"
				receive(nil, waiting and kind == "conflict" and "unsupported" or kind)
			else
				receive(item)
			end
		end
	end
	opts.stdout = vim.schedule_wrap(read)
	local ok, process = pcall(vim.system, argv, opts, vim.schedule_wrap(function(result)
		local missing = result.stderr:find('session target "[^"]+" not found')
		receive(nil, (missing or result.code == 0 and result.signal == 0) and "stale_target" or "disconnected")
	end))
	if ok then return process end
end

return M
