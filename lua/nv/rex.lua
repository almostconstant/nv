local cli = require("nv.rex.cli")
local call, fail = cli.call, cli.fail
local async = vim.async
local M, Server = {}, {}
Server.__index = Server

-- Intern within this handle and selection scope only.
local function ref(r, kind, id, session)
	if not id then return end
	local key = (session and session.id or "") .. id
	if not r.refs[key] then
		local data = { kind = kind, id = id, session = session }
		r.refs[key] = setmetatable({}, {
			__index = data,
			__newindex = function() error("Rex references are read-only") end,
			__metatable = false,
		})
	end
	return r.refs[key]
end

local function valid(r, target, kind)
	if type(target) ~= "table" or target.kind ~= kind or type(target.id) ~= "string" then return false end
	local scope = target.session
	if kind == "window" or kind == "block" then
		if not valid(r, scope, "session") then return false end
	elseif scope ~= nil then
		return false
	end
	return r.refs[(scope and scope.id or "") .. target.id] == target
end

-- Shared local ownership check for pickers and named bindings.
function M._valid(r, target, kind)
	return getmetatable(r) == Server and (kind == nil or valid(r, target, kind))
end

local function string_arg(s)
	if type(s) ~= "string" or s:find("%z") then return false end
	-- Rex accepts UTF-8. Reject broken sequences before JSON can replace bytes.
	if not s:find("[\128-\255]") then return true end
	local chars = vim.fn.str2list(s, true)
	for _, c in ipairs(chars) do
		if c > 0x10ffff or (c >= 0xd800 and c <= 0xdfff) then return false end
	end
	return vim.fn.list2str(chars, true) == s
end

-- The Rex Lua helper can encode empty lists as {}.
local function is_list(value)
	return type(value) == "table" and (next(value) == nil or vim.islist(value))
end

local function nonempty(s)
	return type(s) == "string" and s ~= ""
end

local function positive(n)
	return type(n) == "number" and n > 0 and n % 1 == 0
end

function M.connect()
	local endpoint = vim.env.REX_SERVER
	if endpoint == "" then endpoint = nil end
	if endpoint and not endpoint:match("^unix:///[^?#]+$") then return fail("connect", "unavailable") end
	local r = setmetatable({ endpoint = endpoint, refs = setmetatable({}, { __mode = "v" }) }, Server)
	local status, err = call(r, "connect", nil, "server.status")
	if not status then return nil, err end
	if type(status.instance_id) ~= "string" then return fail("connect", "protocol") end
	r.instance = status.instance_id
	return r
end

function Server:sessions()
	local data, err = call(self, "sessions", nil, "session.list")
	if not data then return nil, err end
	if not is_list(data.sessions) then return fail("sessions", "protocol") end
	local items = {}
	for _, s in ipairs(data.sessions) do
		if type(s) ~= "table" or not nonempty(s.session_id) or (s.label ~= nil and type(s.label) ~= "string") then
			return fail("sessions", "protocol")
		end
		table.insert(items, { ref = ref(self, "session", s.session_id), label = s.label })
	end
	return items
end

function Server:apps(session)
	if session ~= nil and not valid(self, session, "session") then return fail("apps", "invalid_argument") end
	local data, err = call(self, "apps", session, "client.list", {
		kinds = { "app" }, session_id = session and session.id,
	})
	if not data then return nil, err end
	if type(data.clients) ~= "table" then return fail("apps", "protocol", session) end
	local items = {}
	for _, c in ipairs(data.clients) do
		if c.connection_state == "connected" then
			table.insert(items, { ref = ref(self, "app", c.client_id), label = c.info.label })
		end
	end
	return items
end

function Server:inherited_block()
	local id = vim.env.REX_BLOCK
	if not id or not id:match("^block:[%x%-]+$") then return fail("inherited_block", "no_inherited_block") end
	local data, err = call(self, "inherited_block", nil, "target.resolve", { kinds = { "block" }, queries = { id } })
	if not data then return nil, err end
	local t = data.results[1].target
	if not t or t.block_id ~= id then return fail("inherited_block", "no_inherited_block") end
	return ref(self, "block", id, ref(self, "session", t.session_id))
end

local function layout(node, block)
	if node.block_id then return { rect = node.rect, block = block(node.block_id) } end
	local split = node.split
	return { rect = node.rect, direction = split.direction, ratio = split.ratio,
		before = layout(split.before, block), after = layout(split.after, block) }
end

function Server:view(session)
	if not valid(self, session, "session") then return fail("view", "invalid_argument") end
	local data, err = call(self, "view", session, "session.view", { session_id = session.id })
	if not data then return nil, err end
	if data.session_id ~= session.id or type(data.revision) ~= "number" then return fail("view", "protocol", session) end
	local function block(id) return ref(self, "block", id, session) end
	local windows = {}
	for _, w in ipairs(data.windows or {}) do
		local layers = {}
		for _, layer in ipairs(w.layers) do
			table.insert(layers, { kind = layer.kind, bounds = layer.bounds, state = layer.state,
				layout = layout(layer.layout, block) })
		end
		local floating = w.zoomed_block_id ~= w.tiled_zoomed_block_id and w.zoomed_block_id
		table.insert(windows, { ref = ref(self, "window", w.window_id, session), label = w.label,
			focused_block = block(w.focused_block_id), tiled_zoom = block(w.tiled_zoomed_block_id),
			floating_zoom = block(floating), layers = layers })
	end
	return { session = session, revision = data.revision, windows = windows,
		active_window = ref(self, "window", data.active_window_id, session) }
end

function Server:blocks(session)
	if not valid(self, session, "session") then return fail("blocks", "invalid_argument") end
	local data, err = call(self, "blocks", session, "session.list_blocks", { session_id = session.id })
	if not data then return nil, err end
	if not is_list(data.blocks) then return fail("blocks", "protocol", session) end
	local items = {}
	for _, b in ipairs(data.blocks) do
		if type(b) ~= "table" or not nonempty(b.block_id) or not nonempty(b.creator_name)
			or (b.window_id ~= nil and not nonempty(b.window_id)) or (b.label ~= nil and type(b.label) ~= "string") then
			return fail("blocks", "protocol", session)
		end
		table.insert(items, { ref = ref(self, "block", b.block_id, session), label = b.label,
			creator = b.creator_name, flavor = b.flavor, window = ref(self, "window", b.window_id, session) })
	end
	return items
end

local prefixes = { session = true, client = true, window = true, block = true, layer = true, split = true }

function Server:resolve(kind, query, session)
	if not string_arg(query) or not query:find("%S") then return fail("resolve", "invalid_argument") end
	local items, err
	if kind == "session" and session == nil then
		items, err = self:sessions()
	elseif kind == "app" then
		items, err = self:apps(session)
	elseif kind == "block" then
		items, err = self:blocks(session)
	elseif kind == "window" then
		local view
		view, err = self:view(session)
		items = view and view.windows
	else
		return fail("resolve", "invalid_argument")
	end
	if err then err.op = "resolve"; return nil, err end
	local by_id = prefixes[query:match("^(%a+):")]
	local matches = {}
	for _, item in ipairs(items) do
		if item.ref.id == query or (not by_id and item.label and vim.fn.tolower(item.label) == vim.fn.tolower(query)) then
			table.insert(matches, { ref = item.ref, label = item.label })
		end
	end
	if #matches == 0 then return fail("resolve", "not_found") end
	if #matches == 1 then return matches[1].ref end
	local _, ambiguous = fail("resolve", "ambiguous")
	ambiguous.candidates = matches
	return nil, ambiguous
end

local function block_args(b, args)
	return { session_id = b.session.id, block_id = b.id, args = args }
end

local terminal = "com.superlogical.terminal"
local function input(r, op, block, text, event)
	if not valid(r, block, "block") or not string_arg(text) or text == "" then
		return fail(op, "invalid_argument")
	end
	local params = block_args(block)
	if event then
		params.event = event
	else
		params.args = { data = text }
	end
	local value, err = call(r, op, block, event and "block.event" or terminal .. ".write", params)
	if not value then return nil, err end
	if event then
		if next(value) or vim.islist(value) then return fail(op, "protocol", block, true) end
	elseif value.bytes_written ~= #text then
		return fail(op, "protocol", block, true)
	end
	return true
end

function Server:send(block, text)
	return input(self, "send", block, text)
end

function Server:paste(block, text)
	return input(self, "paste", block, text, { type = "paste", payload = { text = text } })
end

function Server:send_key(block, key, opts)
	if opts == nil then opts = {} end
	if type(key) ~= "string" or not key:find("%S") or type(opts) ~= "table"
		or (opts.mods ~= nil and not string_arg(opts.mods)) then
		return fail("send_key", "invalid_argument")
	end
	local cp = opts.unshifted_codepoint
	if cp == nil then cp = 0 end
	if type(cp) ~= "number" or cp % 1 ~= 0 or cp < 0 or cp > 0x10ffff or (cp >= 0xd800 and cp <= 0xdfff) then
		return fail("send_key", "invalid_argument")
	end
	return input(self, "send_key", block, key, { type = "key", payload = {
		key = key, mods = opts.mods or "", unshifted_codepoint = cp, action = "press",
	} })
end

local function child_exit(code)
	if type(code) ~= "number" then return nil end
	if code < 0 then return { no_exit_code = true } end
	return { exit_code = code }
end

local function process(p)
	if p then return { name = p.name, pid = p.pid, cwd = p.cwd } end
end

local function processes(items)
	local result = {}
	for _, p in ipairs(items or {}) do table.insert(result, process(p)) end
	return result
end

local fields = {
	description = "description", cwd = "pwd", title = "title", process = "process", last_exit = "process",
	size = "size", modes = "modes", status = "program_status", ports = "ports",
}

local function field_value(name, v)
	if name == "description" then
		return { label = v.label, creator = v.creator_name, flavor = v.flavor, host_id = v.host_id, owner = v.owner }
	elseif name == "cwd" or name == "title" then
		local value = v[fields[name]]
		if value and (name == "title" or value ~= "") then return { value = value, reporter = v.owner } end
	elseif name == "last_exit" then
		if v.last_exit then return child_exit(v.last_exit.exit_code) end
	elseif name == "process" then
		return { child = process(v.child), foreground = process(v.foreground),
			ancestors = processes(v.ancestors) }
	elseif name == "size" then
		return { rows = v.rows, columns = v.columns, cell_width_px = v.cell_width_px, cell_height_px = v.cell_height_px }
	elseif name == "modes" then
		return { screen = v.screen, modes = v.modes }
	elseif name == "status" then
		local records = {}
		for _, s in ipairs(v.records) do
			table.insert(records, { state = s.state, updated_at = s.updated_at, id = s.id,
				app = s.app, kind = s.kind, progress = s.progress })
		end
		return records
	elseif name == "ports" and v.status ~= "unsupported" then
		return { ports = vim.list_extend({}, v.ports), processes = processes(v.processes),
			partial = v.status ~= "ok", truncated = v.truncated or false }
	end
end

function Server:inspect(block, names)
	if not valid(self, block, "block") or not vim.islist(names) then return fail("inspect", "invalid_argument") end
	for _, name in ipairs(names) do
		if not fields[name] then return fail("inspect", "invalid_argument", block) end
	end
	local args = block_args(block)
	local info, err = call(self, "inspect", block, "session.describe_block", args)
	if not info then return nil, err end
	local cache = { description = info.block }
	local values, unavailable = {}, {}
	for _, name in ipairs(names) do
		local method = fields[name]
		if not cache[method] and info.block.creator_name == terminal and info.api and info.api.methods[method] then
			cache[method], err = call(self, "inspect", block, terminal .. "." .. method, args)
			if err and err.kind ~= "unsupported" then return nil, err end
		end
		local data = cache[method]
		if data then values[name] = field_value(name, data) end
		if not values[name] then
			unavailable[name] = data and name ~= "ports" and "unreported" or "unsupported"
		end
	end
	return { block = block, values = values, unavailable = unavailable }
end

function Server:capture(block, opts)
	if not valid(self, block, "block") or type(opts) ~= "table" or not positive(opts.max_bytes) then
		return fail("capture", "invalid_argument")
	end
	local limit = opts.max_bytes
	local method, args = "format", { format = "text" }
	local parts, length, more = {}, 0, true
	while more and length < limit do
		-- Rex counts JSON-escaped bytes and caps each chunk. Limit the decoded prefix below.
		args.max_bytes = math.min(983040, math.max(8, limit - length))
		local data, err = call(self, "capture", block, terminal .. "." .. method, block_args(block, args))
		if not data then
			if err.kind == "conflict" then return fail("capture", "unsupported", block) end
			return nil, err
		end
		local text = data.content or data.data
		more = data.id ~= nil and not data.eof
		if type(text) ~= "string" or (text == "" and more) then return fail("capture", "protocol", block) end
		table.insert(parts, text)
		length = length + #text
		method, args = "blob_read", { id = data.id, offset = length }
	end
	local text = table.concat(parts)
	limit = math.min(limit, #text)
	while text:byte(limit + 1) and bit.band(text:byte(limit + 1), 0xc0) == 0x80 do limit = limit - 1 end
	return { text = text:sub(1, limit), truncated = more or length > limit }
end

local sides = {
	left = { "horizontal", "before" }, right = { "horizontal", "after" },
	above = { "vertical", "before" }, below = { "vertical", "after" },
}

function Server:spawn(place, program)
	if type(place) ~= "table" or type(program) ~= "table" or not vim.islist(program.argv)
		or #program.argv == 0 or program.argv[1] == ""
		or (program.label ~= nil and not string_arg(program.label))
		or (program.cwd_hint ~= nil and not string_arg(program.cwd_hint))
		or (program.keep_open ~= nil and type(program.keep_open) ~= "boolean")
		or (program.focus ~= nil and type(program.focus) ~= "boolean") then
		return fail("spawn", "invalid_argument")
	end
	for _, arg in ipairs(program.argv) do
		if not string_arg(arg) then return fail("spawn", "invalid_argument") end
	end
	local options = { shell = "none", login = false, command = program.argv, cwd = program.cwd_hint,
		exit = { on_completion = not program.keep_open } }
	local p = { focus = program.focus or false,
		layout = { block = { flavor = terminal .. ".shell", label = program.label, options = options } } }
	local method, session
	if valid(self, place.in_session, "session") and place.beside == nil and place.side == nil then
		method, session = "session.new_window", place.in_session
	elseif valid(self, place.beside, "block") and sides[place.side] and place.in_session == nil then
		method, session = "session.new_split", place.beside.session
		p.direction, p.side = unpack(sides[place.side])
		p.anchor_id = place.beside.id
	else
		return fail("spawn", "invalid_argument")
	end
	p.session_id = session.id
	local data, err = call(self, "spawn", place.beside or session, method, p)
	if not data then return nil, err end
	if not data.block_ids or not data.block_ids[1] then return fail("spawn", "protocol", session, true) end
	return ref(self, "block", data.block_ids[1], session)
end

function Server:focus(target)
	if not valid(self, target, "block") and not valid(self, target, "window") then
		return fail("focus", "invalid_argument")
	end
	local params = { session_id = target.session.id, [target.kind .. "_id"] = target.id }
	local data, err = call(self, "focus", target, "session.focus_" .. target.kind, params)
	if not data then return nil, err end
	return true
end

function Server:actions(app)
	if not valid(self, app, "app") then return fail("actions", "invalid_argument") end
	local data, err = call(self, "actions", app, "client.inspect", { client_id = app.id })
	if not data then return nil, err end
	if not data.client or data.client.client_id ~= app.id then return fail("actions", "protocol", app) end
	if data.client.connection_state ~= "connected" then return fail("actions", "unavailable", app) end
	local actions = {}
	for _, a in ipairs(data.actions or {}) do
		table.insert(actions, { name = a.name, args_schema = a.args or vim.empty_dict() })
	end
	return actions
end

-- Nulls disappear in Rex Lua, which could change the meaning of an action.
local function action_value(value, seen)
	if type(value) == "string" then return string_arg(value) end
	if type(value) ~= "table" then return type(value) == "number" or type(value) == "boolean" end
	if seen[value] then return false end
	seen[value] = true
	local list = vim.islist(value)
	for key, child in pairs(value) do
		if not (list or string_arg(key)) or not action_value(child, seen) then return false end
	end
	seen[value] = nil
	return true
end

function Server:act(app, name, args)
	if not string_arg(name) or name == "" or type(args) ~= "table" or (next(args) and vim.islist(args)) then
		return fail("act", "invalid_argument")
	end
	if not action_value(args, {}) then return fail("act", "invalid_argument", app) end
	local actions, err = self:actions(app)
	if not actions then err.op = "act"; return nil, err end
	if not vim.iter(actions):any(function(a) return name == a.name end) then
		return fail("act", "unsupported", app)
	end
	-- Rex validates the advertised schema before forwarding to this client.
	local data, why = call(self, "act", app, "client.perform", {
		client_id = app.id, action = name, args = next(args) and args or vim.empty_dict(),
	})
	if not data then return nil, why end
	if data.performed_by ~= app.id then return fail("act", "protocol", app, true) end
	return { app = app, result = data.result }
end

local function wait_for_exit(r, block)
	return async.await(function(done)
		local finished = false
		local process = cli.listen(r, block, { "terminal.child_exited" }, true, function(item, reason)
			if finished or item and item.ready then return end
			finished = true
			if reason or item.name == "block_closed" then
				done(fail("wait", reason or "stale_target", block))
			elseif item.exit_code == nil then
				done(fail("wait", "protocol", block))
			else
				done(child_exit(item.exit_code))
			end
		end)
		if not process then done(fail("wait", "unavailable", block)) end
		return process
	end)
end

function Server:wait(block, opts)
	if not valid(self, block, "block") or type(opts) ~= "table" or not positive(opts.timeout_ms) then
		return fail("wait", "invalid_argument")
	end
	local ok, value, err = pcall(async.timeout, opts.timeout_ms, async.run(wait_for_exit, self, block))
	if not ok and value ~= "timeout" then error(value, 0) end
	async.await(vim.schedule) -- Timer and process cleanup can resume in a fast event.
	if not ok then return fail("wait", "timeout", block) end
	return value, err
end

local events = {
	session_view_changed = true, block_closed = true,
	["terminal.child_exited"] = true, ["terminal.pwd_changed"] = true,
	["terminal.title_changed"] = true, ["terminal.process_changed"] = true,
	["terminal.size_changed"] = true, ["terminal.ports_changed"] = true,
	["terminal.program_status_changed"] = true, ["terminal.program_status_removed"] = true,
	["terminal.bell"] = true,
}

function Server:watch(target, names, on_event, on_close)
	if not (valid(self, target, "session") or valid(self, target, "block"))
		or not vim.islist(names) or #names == 0 or type(on_event) ~= "function" or type(on_close) ~= "function" then
		return fail("watch", "invalid_argument")
	end
	local wanted = {}
	for _, name in ipairs(names) do
		if not events[name] or (target.session and name == "session_view_changed") then
			return fail("watch", "invalid_argument", target)
		end
		wanted[name] = true
	end

	local session = target.session or target
	local queue, sub = {}, {}
	local process, ready, startup, reason, active, finished
	local function pump()
		if not ready or active or finished then return end
		local event = table.remove(queue, 1)
		if event then
			active = true
			async.run(on_event, event):on_complete(function(err)
				active = false
				if err and reason ~= "closed" then
					queue, reason = {}, "callback_error"
					process:close()
				end
				vim.schedule(pump)
			end)
		elseif reason then
			finished = true
			on_close(reason)
		end
	end
	function sub:close()
		if finished or reason == "closed" then return end
		queue, reason = {}, "closed"
		process:close()
		vim.schedule(pump)
	end

	local function receive(item, problem)
		if reason then return end
		if problem then
			if not ready then
				reason = problem
			elseif problem == "stale_target" then
				reason = "target_gone"
			else
				reason = problem == "disconnected" and "disconnected" or "delivery_lost"
			end
		elseif item.ready then
			ready = true
		elseif not target.session or item.block == target.id then
			local data = {}
			if item.name == "terminal.child_exited" then data = child_exit(item.exit_code) end
			if item.name == "session_view_changed" then data.revision = item.revision end
			if not data or (wanted[item.name] and #queue >= 1024) then
				reason = "delivery_lost"
			elseif wanted[item.name] then
				table.insert(queue, { name = item.name, session = session, data = data,
					block = ref(self, "block", item.block, session), window = ref(self, "window", item.window, session) })
			end
			if target.session and item.name == "block_closed" and not reason then
				reason = ready and "target_gone" or "stale_target"
			end
		end
		if reason then process:close() end
		if startup and (ready or reason) then
			local done = startup
			startup = nil
			done()
		end
		if ready then vim.schedule(pump) end
	end

	async.await(function(done)
		startup = done
		process = cli.listen(self, target, vim.tbl_keys(wanted), false, receive)
		if not process then reason = "unavailable"; done(); return end
		return { close = function(_, resume)
			if ready then return resume() end
			reason = reason or "closed"
			process:close(vim.schedule_wrap(resume))
		end }
	end)
	if not ready then return fail("watch", reason, target) end
	return sub
end

return M
