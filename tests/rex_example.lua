return function(r, session, until_true, close)
	local run, home = vim.async.run, vim.env.HOME
	local targets, pick = require("nv.rex.targets"), require("mini.pick")
	local example = dofile("contrib/rex-text.lua")
	local receiver = assert(run(r.spawn, r, { in_session = session }, {
		argv = { "python3", vim.uv.cwd() .. "/tests/rex_example.py" },
		cwd_hint = home, label = "cherryreceiver",
	}):wait(4000))
	local function wait_mode(enabled)
		until_true(function()
			local info = assert(run(r.inspect, r, receiver, { "modes" }):wait(3000))
			return vim.iter(info.values.modes.modes):any(function(mode)
				return mode.name == "bracketed_paste" and mode.set == enabled
			end)
		end)
	end
	wait_mode(true)

	local system, confirm, notify = vim.system, vim.fn.confirm, vim.notify
	local requests, answer, warning = 0, 2, nil
	vim.system = function(cmd, opts, cb)
		if opts and opts.stdin and vim.json.decode(opts.stdin).method == "block.event" then
			requests = requests + 1
		end
		return system(cmd, opts, cb)
	end
	vim.fn.confirm = function(prompt, _, default)
		assert(prompt:find(session.id, 1, true) and prompt:find(receiver.id, 1, true) and default == 2)
		return answer
	end
	vim.notify = function(message) warning = message end
	vim.api.nvim_create_autocmd("User", {
		pattern = "MiniPickStart", once = true, callback = function()
			pick.set_picker_query(vim.split("cherryreceiver", ""))
			vim.schedule(function() vim.api.nvim_feedkeys("\r", "t", false) end)
		end,
	})
	local pair = assert(example.choose("review"):wait(5000), warning)
	assert(pair.server.instance == r.instance and pair.server.endpoint == r.endpoint)
	assert(pair.block.id == receiver.id and pair.block.session.id == session.id)
	assert(targets.get("review").block == pair.block and requests == 0)

	local function select_rows(...)
		vim.api.nvim_buf_set_lines(0, 0, -1, false, { ... })
		vim.cmd.normal({ args = { "ggVG\27" }, bang = true })
	end
	local function refused()
		local before = requests
		warning = nil
		assert(not example.paste("review"):wait(3000))
		assert(warning and requests == before)
	end
	for _, text in ipairs({ "", "a\27b", "c\127d" }) do
		select_rows(text)
		refused()
	end
	select_rows("valid")
	assert(not example.paste("review"):wait(3000) and requests == 0)
	answer = 1
	for _, flags in ipairs({ {}, { { name = "bracketed_paste", set = 1 } } }) do
		pair.server.inspect = function() return { values = { modes = { modes = flags } } } end
		refused()
	end
	pair.server.inspect = nil
	pair.server.paste = function() return nil, { message = "Lost reply", outcome_unknown = true } end
	refused()
	assert(warning:find("Check the receiver", 1, true))
	pair.server.paste = nil

	select_rows("hé\t", "there")
	local task = example.paste("review")
	assert(task:status() == "awaiting")
	local edited
	vim.schedule(function()
		select_rows("changed")
		assert(targets.delete("review"))
		edited = not task:completed()
	end)
	assert(task:wait(5000) and edited and requests == 1)
	assert(targets.set("review", pair.server, pair.block))
	local function input()
		return table.concat(vim.fn.readfile(home .. "/example-input", "b"), "\n")
	end
	local first = "\27[200~hé\t\nthere\27[201~"
	until_true(function()
		local capture = assert(run(r.capture, r, receiver, { max_bytes = 128 }):wait(3000))
		return capture.text:find("keep this private", 1, true) ~= nil
	end)
	assert(input() == first)

	local buf = assert(example.snapshot("review", #"reply: cherry\nkeep"):wait(5000))
	assert(vim.api.nvim_get_current_buf() == buf and vim.bo[buf].buftype == "nofile")
	assert(vim.wo.winbar:find("truncated = true", 1, true) and not vim.bo[buf].modifiable)
	assert(vim.deep_equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), { "reply: cherry", "keep" }))
	refused() -- The fresh scratch buffer has no completed selection.
	vim.cmd.normal({ args = { "gg07lv5l\27" }, bang = true })
	assert(input() == first and requests == 1)
	assert(example.paste("review"):wait(5000))
	wait_mode(false)
	assert(input() == first .. "\27[200~cherry\27[201~" and requests == 2)
	refused()
	vim.system, vim.fn.confirm, vim.notify = system, confirm, notify
	vim.api.nvim_win_close(0, false)
	assert(targets.delete("review"))
	close(receiver)
	print("example picker, paste guards, scratch snapshot and explicit partial return passed")
end
