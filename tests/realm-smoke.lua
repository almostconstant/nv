-- Test init for realm-smoke.sh. Let Neovim load plugin/realm.lua normally.
vim.opt.runtimepath = { vim.env.REALM_SMOKE_RTP, vim.env.VIMRUNTIME }
vim.opt.packpath = vim.opt.runtimepath:get()
local root = vim.env.MONARCH_REALM_ROOT
local calls, messages = {}, {}
vim.notify = function(msg, level) table.insert(messages, { text = msg, level = level }) end
vim.system = function(argv, opts, callback)
	local command = table.concat(argv, " ")
	table.insert(calls, command)
	assert(root and opts.env.MONARCH_REALM_ROOT == root)
	local replies = {
		["monarch context realm"] = { realm = { root = root, id = "sample" } },
		["monarch province list"] = { provinces = {
			{ address = "tools/editor", kind = "workspace", path = "provinces/tools/editor" },
		} },
	}
	local stdout = vim.json.encode({ ok = true, data = assert(replies[command], command) })
	vim.schedule(function() callback({ code = 0, stdout = stdout }) end)
	return { close = function(_, closed) if closed then closed() end end }
end

local function check()
	local version = vim.version()
	assert(version.major == 0 and version.minor == 13 and not version.prerelease, "Expected stable Neovim 0.13.x")
	assert(vim.fn.exists(":Realm") == 2, "Plugin did not register :Realm")
	local path = require("realm").path
	assert(type(path) == "function", "Missing breadcrumb API")
	if not root then
		assert(#calls == 0 and #messages == 0, "Unselected startup must be quiet")
		assert(#vim.fn.getcompletion("Realm province ", "cmdline") == 0 and #calls == 0)
		return
	end

	local base = vim.uv.fs_realpath(root)
	local province = base .. "/provinces/tools/editor"
	local label = "sample › tools/editor › source.txt"
	assert(vim.wait(2000, function() return path() == label end), "Startup breadcrumb: " .. path())
	assert(vim.deep_equal(calls, { "monarch context realm", "monarch province list" }))
	assert(#vim.api.nvim_list_wins() == 1 and vim.api.nvim_buf_get_name(0) == province .. "/source.txt")
	assert(path() == label)
	for _, line in ipairs({ "Realm province tools/", "vertical Realm tools/" }) do
		assert(vim.tbl_contains(vim.fn.getcompletion(line, "cmdline"), "tools/editor"), line)
	end
	vim.cmd("Realm tcd")
	assert(vim.fn.getcwd(-1, 0) == province and #calls == 2, "Expected cached, synchronous tcd")

	local function opens(command, target)
		vim.cmd(command)
		assert(vim.wait(2000, function() return vim.api.nvim_buf_get_name(0) == target end), command .. ": " .. target)
		assert(vim.bo.buftype == "" and vim.fn.getcwd(-1, 0) == province)
	end
	opens("Realm", province .. "/MAP.md")
	opens("Realm /", base .. "/MAP.md")
	opens("Realm tools/editor", province .. "/MAP.md")
	vim.g.realm_landing_file = "notes/start % here.md"
	opens("Realm /", base .. "/notes/start % here.md")
	opens("Realm /tools/editor", province .. "/notes/start % here.md")

	local function unavailable(command, feature)
		local before = #messages
		vim.cmd(command)
		assert(vim.wait(2000, function() return #messages > before end), command .. " gave no feedback")
		local last = messages[#messages]
		local msg = last.text:lower()
		assert(last.level == vim.log.levels.ERROR and msg:find(feature), msg)
		assert(not msg:find("no file") and not msg:find("package.preload", 1, true) and not msg:find("stack traceback"), msg)
	end
	unavailable("Realm root", "mini[. ]?files")
	unavailable("Realm province tools/editor", "mini[. ]?files")
	unavailable("Realm provinces", "mini[. ]?pick")
end

vim.api.nvim_create_autocmd("VimEnter", {
	group = vim.api.nvim_create_augroup("realm.smoke", { clear = true }),
	desc = "Check standalone Realm after normal startup",
	once = true,
	callback = vim.schedule_wrap(function()
		local ok, err = xpcall(check, debug.traceback)
		if not ok or vim.v.errmsg ~= "" then
			print(err or vim.v.errmsg, vim.inspect(calls), vim.inspect(messages))
			vim.cmd.cquit(1)
		end
		print("Standalone Realm passed: " .. (root and "selected" or "unselected"))
		vim.cmd.qa()
	end),
})
