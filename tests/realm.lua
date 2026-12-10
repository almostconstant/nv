-- Synthetic files and CLI responses only; run through tests/config.sh.
local realm = require("nv.realm")
local pick = require("mini.pick")
local tmp = vim.fn.tempname() .. " realm % space"
local root = tmp .. "/sample"
local child = root .. "/provinces/tools/editor"
local outside = tmp .. "/sample-other"
local system, notify, start = vim.system, vim.notify, pick.start
local env = vim.env.MONARCH_REALM_ROOT
local calls, errors, mode = {}, {}, "ok"
local cwd = vim.fn.getcwd()
local function file(path)
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	vim.fn.writefile({ "# Synthetic map" }, path)
end
file(root .. "/MAP.md")
file(child .. "/MAP.md")
file(outside .. "/MAP.md")

vim.notify = function(message) table.insert(errors, message) end
vim.system = function(argv, opts)
	table.insert(calls, argv)
	assert(opts.env.MONARCH_REALM_ROOT == root and opts.text, "Explicit editor-host realm environment")
	assert(argv[1] == "monarch" and #argv == 3, "Argv invocation, no shell")
	if mode == "missing-cli" then error("ENOENT: monarch") end
	local data
	if argv[2] == "context" then
		assert(argv[3] == "realm")
		data = { realm = { root = root, id = "sample" } }
	else
		assert(argv[2] == "province" and argv[3] == "list")
		data = { provinces = { { address = "tools/editor", path = "provinces/tools/editor" } } }
		if mode == "bad-path" then data.provinces[1].path = "../escape" end
	end
	return { wait = function(_, timeout)
		assert(timeout == 3000, "Bound CLI waits")
		if mode == "failed" then return { code = 1, stderr = "realm unavailable" } end
		return { code = 0, stdout = mode == "bad-json" and "not json" or vim.json.encode({ ok = true, data = data }) }
	end }
end

local ok, err = xpcall(function()
	vim.env.MONARCH_REALM_ROOT = nil
	local before = #calls
	vim.cmd("Realm root")
	assert(#calls == before and errors[#errors]:find("MONARCH_REALM_ROOT"), "No realm autodiscovery")
	vim.env.MONARCH_REALM_ROOT = root
	vim.fn.setqflist({}, " ", { title = "keep me", items = { { filename = outside .. "/MAP.md", lnum = 1 } } })
	local qfid = vim.fn.getqflist({ id = 0 }).id
	vim.fn.setloclist(0, {}, " ", { title = "keep local", items = { { filename = outside .. "/MAP.md", lnum = 1 } } })
	local locid = vim.fn.getloclist(0, { id = 0 }).id
	vim.cmd("Realm root")
	assert(vim.api.nvim_buf_get_name(0) == root .. "/MAP.md", vim.inspect({ name = vim.api.nvim_buf_get_name(0), errors = errors }))
	assert(realm.path() == "sample › MAP.md")
	vim.cmd("Realm province tools/editor")
	assert(vim.api.nvim_buf_get_name(0) == child .. "/MAP.md")
	assert(realm.path() == "sample › tools/editor › MAP.md", "Full nested address")
	assert(vim.fn.getqflist({ id = 0 }).id == qfid and vim.fn.getcwd() == cwd, "Jumps preserve quickfix and cwd")
	assert(vim.fn.getloclist(0, { id = 0 }).id == locid, "Jumps preserve location list")
	local winbar = " %<%{v:lua.require'nv.realm'.path()} %m"
	assert(vim.api.nvim_eval_statusline(winbar, { winid = 0 }).str:find("sample › tools/editor › MAP.md", 1, true))
	assert(vim.deep_equal(vim.fn.getcompletion("Realm province tools/", "cmdline"), { "tools/editor" }))
	assert(vim.tbl_contains(vim.fn.getcompletion("Realm pro", "cmdline"), "provinces"))
	before = #calls
	local saved_system, realpath = vim.system, vim.uv.fs_realpath
	vim.system = function() error("Redraw CLI I/O") end
	vim.uv.fs_realpath = function() error("Redraw filesystem I/O") end
	for _ = 1, 10 do assert(realm.path() == "sample › tools/editor › MAP.md") end
	vim.system, vim.uv.fs_realpath = saved_system, realpath
	assert(#calls == before)
	vim.cmd.edit({ args = { outside .. "/MAP.md" }, magic = { file = false } })
	assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "), "Sibling prefix is outside realm")
	assert(vim.uv.fs_symlink(outside, root .. "/escape"))
	vim.cmd.edit({ args = { root .. "/escape/new.lua" }, magic = { file = false } })
	assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "), "Symlink escape has normal path")
	assert(vim.uv.fs_symlink(child, tmp .. "/alias"))
	vim.cmd.edit({ args = { tmp .. "/alias/new.lua" }, magic = { file = false } })
	assert(realm.path() == "sample › tools/editor › new.lua", "New file through symlink has canonical scope")
	vim.cmd.enew()
	assert(realm.path() == "", "Unnamed buffer has no realm label")
	vim.bo.buftype = "nofile"
	vim.api.nvim_buf_set_name(0, child .. "/scratch")
	assert(not realm.path():find("tools/editor", 1, true), "Special buffer has normal winbar")
	vim.cmd.edit({ args = { root .. "/MAP.md" }, magic = { file = false } })
	local count, current = #vim.api.nvim_list_bufs(), vim.api.nvim_get_current_buf()
	vim.fn.delete(child .. "/MAP.md")
	vim.cmd("Realm province tools/editor")
	assert(errors[#errors]:find("Missing or unreadable MAP.md", 1, true))
	assert(#vim.api.nvim_list_bufs() == count and vim.api.nvim_get_current_buf() == current, "Missing map creates no phantom buffer")
	vim.cmd("Realm province unknown")
	assert(errors[#errors]:find("Unknown province", 1, true))
	local source
	pick.start = function(opts) source = opts.source end
	vim.cmd("Realm provinces")
	assert(source.items[1].text == "tools/editor" and source.items[1].path == child .. "/MAP.md")
	source.choose(source.items[1])
	source.choose_marked(source.items)
	assert(vim.fn.getqflist({ id = 0 }).id == qfid, "Missing picker maps leave previous list intact")
	-- Discard the deleted file's old ftplugin state before recreating the fixture.
	vim.api.nvim_buf_delete(vim.fn.bufnr(child .. "/MAP.md"), { force = true })
	file(child .. "/MAP.md")
	source.choose(source.items[1])
	assert(vim.api.nvim_buf_get_name(0) == child .. "/MAP.md", "Picker uses default file choice")
	source.choose_marked(source.items)
	assert(vim.fn.getqflist({ id = 0 }).id ~= qfid, "Default marked choice creates a new quickfix list")
	vim.cmd.colder()
	assert(vim.fn.getqflist({ id = 0 }).id == qfid, "Previous quickfix list is retained")
	assert(vim.fn.getcwd() == cwd)
	for _, broken in ipairs({ "missing-cli", "failed", "bad-json", "bad-path" }) do
		mode = broken
		before = #errors
		vim.cmd("Realm root")
		assert(#errors == before + 1, "Visible failure: " .. broken)
		assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "), "Failed realm clears stale scope")
	end
	vim.env.MONARCH_REALM_ROOT = nil
	assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "))
end, debug.traceback)
vim.system, vim.notify, pick.start = system, notify, start
vim.env.MONARCH_REALM_ROOT = env
vim.fn.delete(tmp, "rf")
assert(ok, err)
print("Realm behavior checks passed")
