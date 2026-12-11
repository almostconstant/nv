local fixture = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)) .. "/rex_app.py"

local function success(value, err)
	assert(value and not err, vim.inspect(err))
	return value
end

local function failure(kind, unknown, value, err)
	assert(value == nil and err.op == "act" and err.kind == kind, vim.inspect(err))
	assert((err.outcome_unknown or false) == unknown, vim.inspect(err))
	assert(not err.message:find("private fixture diagnostic", 1, true))
end

return function(r, session, socket_path, instance_id)
	local log = ""
	local app = vim.system({ "python3", "-B", fixture, socket_path, instance_id, session.id }, {
		stdout = function(_, data) log = log .. (data or "") end,
	})
	local function output(marker)
		assert(vim.wait(3000, function() return log:find(marker, 1, true) ~= nil end), "Missing " .. marker .. log)
		return log
	end

	local run = vim.async.run
	local pending, queued
	local ok, problem = xpcall(function()
		local ready = output("\n")
		local chosen, decoy = ready:match("^ready (%S+) (%S+)\n$")
		assert(chosen and decoy and chosen ~= decoy, ready)
		local attached = success(run(r.apps, r, session):wait(3000))
		assert(#attached == 1 and attached[1].ref.id == chosen)
		local client = success(run(r.resolve, r, "app", "CHOSEN"):wait(3000))
		assert(client.id == chosen and client.kind == "app")
		local actions = success(run(r.actions, r, client):wait(3000))
		local action = vim.iter(actions):find(function(a) return a.name == "test.ok" end)
		assert(#actions == 4 and action.args_schema.properties.n.type == "integer")
		local function act(name, n)
			return run(r.act, r, client, "test." .. name, { n = n })
		end
		failure("unsupported", false, act("missing", 1):wait(3000))
		failure("invalid_argument", false, act("ok", "wrong"):wait(3000))
		failure("invalid_argument", false, act("ok", vim.NIL):wait(3000))
		failure("invalid_argument", false, act("ok", function() end):wait(3000))
		-- Simulate replacement between discovery and dispatch with the client ID still live.
		r.actions = function()
			r.instance = "replaced"
			return actions
		end
		failure("stale_target", false, act("ok", 1):wait(3000))
		r.actions, r.instance = nil, instance_id
		failure("refused", false, act("refuse", 1):wait(3000))

		-- The second call spends over 10s in total but only 1s at the front of the queue.
		pending = act("timeout", 1)
		output("chosen test.timeout\n")
		local start = vim.uv.hrtime()
		queued = run(r.act, r, client, "test.ok", { n = 1000, nested = { {}, false } })
		failure("timeout", true, pending:wait(15000))
		local ack = success(queued:wait(5000))
		assert(vim.deep_equal(ack.result.items, { 1, vim.NIL, 3 }) and ack.result.absent == vim.NIL)
		assert(vim.islist(ack.result.empty) and not next(ack.result.empty))
		assert(not vim.islist(ack.result.obj) and not next(ack.result.obj))
		assert(ack.app.id == chosen and ack.result.ok and vim.uv.hrtime() - start > 10e9)

		failure("unavailable", true, act("drop", 1):wait(3000))
		-- A lost app can reconnect, but discovery and further dispatch must skip it.
		local live = success(run(r.apps, r):wait(3000))
		assert(#live == 1 and live[1].ref.id == decoy)
		local actions_lost, err = run(r.actions, r, client):wait(3000)
		assert(not actions_lost and err.kind == "unavailable")
		failure("unavailable", false, act("ok", 1):wait(3000))
		local log = output("chosen test.drop\n")
		assert(log == ready .. "chosen test.refuse\nchosen test.timeout\nchosen test.ok\nchosen test.drop\n", log)
	end, debug.traceback)
	if pending then pending:close() end
	if queued then queued:close() end
	app:close()
	app:wait(3000)
	assert(ok, problem)
end
