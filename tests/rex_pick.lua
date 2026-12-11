return function(r, s, other, api)
	local block = require("nv.rex.pick").block
	local run = vim.async.run
	local function reject(kind, result, err)
		assert(result == nil and err and err.kind == kind and err.op == "block" and err.message, vim.inspect(err))
		assert(not vim.inspect(err):find("private"))
	end
	local function rejected(kind, opts) reject(kind, run(block, r, opts):wait(4000)) end
	reject("invalid_argument", run(block, {}):wait())
	rejected("invalid_argument", false)
	rejected("invalid_argument", { filter = true })
	local foreign = assert(run(require("nv.rex").connect):wait())
	rejected("invalid_argument", { session = assert(run(foreign.sessions, foreign):wait())[1].ref })
	assert(not package.loaded["mini.pick"])
	rejected("unavailable")

	vim.opt.rtp:prepend(vim.env.NV_REX_MINI)
	local pick = require("mini.pick")
	local source = debug.getinfo(pick.start, "S").source:sub(2)
	assert(vim.uv.fs_realpath(source) == vim.uv.fs_realpath(vim.env.NV_REX_MINI .. "/lua/mini/pick.lua"))
	print("Mini Pick", source)
	pick.setup()
	rejected("not_found")
	local original = vim.system
	for _, reply in ipairs({
		{ sessions = { {} } },
		{ blocks = { { window_id = "window:1", creator_name = "com.superlogical.terminal" } } },
		{ blocks = { { block_id = "block:1" } } },
		{ blocks = { false } },
	}) do
		vim.system = function(cmd, opts, cb)
			if reply.blocks and vim.json.decode(opts.stdin).method == "session.list" then
				return original(cmd, opts, cb)
			end
			vim.schedule(function() cb({ code = 0, signal = 0, stdout = vim.json.encode({ value = reply }) }) end)
		end
		rejected("protocol", { session = s })
		assert(not pick.is_picker_active())
	end
	vim.system = original
	local file = vim.env.HOME .. "/private"
	vim.fn.writefile({ "file contents" }, file)
	local function spawn(session)
		return assert(run(r.spawn, r, { in_session = session }, { argv = { "/bin/cat" }, label = file }):wait())
	end
	local a, b, detached = spawn(s), spawn(other), spawn(s)
	api("session.detach_block", { session_id = s.id, block_id = detached.id })
	local nonterminal = api("session.new_block", { session_id = s.id, flavor = "com.superlogical.onboarding.onboarding" })
	rejected("invalid_argument", { session = a })
	rejected("failed", { filter = function() error("private diagnostic") end })
	rejected("not_found", { filter = function() return false end })

	-- Destroy a session after listing it, before listing its blocks.
	api("session.create", { label = "Transient" })
	local lost = assert(run(r.resolve, r, "session", "Transient"):wait())
	local blocks = r.blocks
	r.blocks = function(self, session)
		assert(session == lost)
		api("session.destroy", { session_id = lost.id })
		return blocks(self, session)
	end
	rejected("stale_target", { session = lost })
	r.blocks = nil
	rejected("stale_target", { session = lost })

	local function once(pattern, fn)
		vim.api.nvim_create_autocmd("User", { pattern = pattern, once = true, callback = fn })
	end
	local function keys(input) vim.api.nvim_feedkeys(vim.keycode(input), "t", false) end
	local function drive(action, opts)
		once("MiniPickStart", action)
		return run(block, r, opts):wait(4000)
	end
	local function state()
		return { vim.api.nvim_list_wins(), vim.api.nvim_list_tabpages(), vim.api.nvim_get_current_win(),
			vim.api.nvim_get_current_buf(), vim.fn.getqflist({ all = 0 }), require("nv.rex.targets").list() }
	end
	local system, unexpected = vim.system
	vim.system = function(cmd, opts, cb)
		local method = vim.json.decode(opts.stdin).method
		if method ~= "session.list" and method ~= "session.list_blocks" then
			unexpected = method
			error("Unexpected request")
		end
		return system(cmd, opts, cb)
	end
	vim.fn.setqflist({ { text = "untouched" } })
	local before = state()
	local function clean()
		assert(not unexpected and not pick.is_picker_active() and vim.deep_equal(state(), before))
	end
	local seen, choices = {}
	local function filter(item)
		assert(item.window and item.creator == "com.superlogical.terminal" and item.flavor and item.label == file)
		assert(item.session.ref == item.ref.session and item.session.label)
		seen[item.ref] = true
		return 1
	end
	local choice = drive(function()
		choices = pick.get_picker_matches().all
		pick.set_picker_query(vim.split(b.id, ""))
		vim.schedule(function() keys("<CR>") end)
	end, { filter = filter })
	assert(choice == b and #choices == 2 and seen[a] and seen[b] and not seen[detached])
	seen = {}
	assert(drive(function() keys("<CR>") end, { session = s, filter = filter }) == a)
	assert(seen[a] and not seen[b])
	clean()

	local preview, read = nil, false
	local readfile, open = vim.fn.readfile, vim.uv.fs_open
	vim.fn.readfile = function(path, ...)
		if path == file then read = true end
		return readfile(path, ...)
	end
	vim.uv.fs_open = function(path, ...)
		if path == file then read = true end
		return open(path, ...)
	end
	once("MiniPickStop", function() preview = vim.api.nvim_buf_get_lines(0, 0, -1, false) end)
	reject("cancelled", drive(function() keys("<C-s><C-v><C-t><C-x><M-CR><Tab><Esc>") end, { session = s }))
	vim.fn.readfile, vim.uv.fs_open = readfile, open
	assert(not read and vim.fn.bufnr(file) == -1)
	assert(vim.deep_equal(preview, { "Test", file, s.id, a.id }), vim.inspect(preview))
	clean()
	reject("cancelled", drive(function() keys("<C-c>") end))
	reject("cancelled", drive(pick.stop))
	clean()

	local task, returned
	local function launch(opts)
		task = run(function()
			block(r, opts)
			returned = true
		end)
		local ok, why = task:pwait(4000)
		assert(not ok and why == "closed" and not returned, vim.inspect(why))
		clean()
	end
	-- Enqueue cancellation ahead of the scheduled launch.
	local launches = 0
	local watch = vim.api.nvim_create_autocmd("User", { pattern = "MiniPickStart", callback = function()
		launches = launches + 1
		pick.stop()
	end })
	launch({ session = s, filter = function()
		vim.schedule(function() task:close() end)
		return true
	end })
	run(vim.async.await, vim.schedule):wait()
	vim.api.nvim_del_autocmd(watch)
	assert(launches == 0)
	once("MiniPickStart", function() task:close() end)
	launch()
	once("MiniPickStart", function() keys("<CR>") end)
	assert(pick.builtin.resume() and not returned)
	clean()

	-- Delay cleanup until another picker owns the UI.
	local delayed
	once("MiniPickStart", function()
		local schedule = vim.schedule
		vim.schedule = function(fn) delayed = fn end
		task:close()
		vim.schedule = schedule
		pick.stop()
	end)
	launch()
	assert(delayed)
	local value, err, still_active, chosen
	once("MiniPickStart", function()
		local win = pick.get_picker_state().windows.main
		delayed()
		value, err = run(block, r):wait(4000)
		still_active = pick.is_picker_active() and pick.get_picker_state().windows.main == win
		keys("<CR>")
	end)
	pick.start({ source = { items = { "unrelated" }, choose = function(item) chosen = item end } })
	reject("conflict", value, err)
	assert(still_active and chosen == "unrelated" and not returned)
	clean()

	vim.system = system
	api("block.close", { session_id = s.id, block_id = nonterminal.block_id })
	for _, ref in ipairs({ a, b, detached }) do api("block.close", { session_id = ref.session.id, block_id = ref.id }) end
	print("Mini Pick selection, preview, scope, cancellation and ownership passed")
end
