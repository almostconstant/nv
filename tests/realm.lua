-- Synthetic files and CLI responses only; run through tests/config.sh.
local realm = require("nv.realm")
local pick = require("mini.pick")
local files = require("mini.files")
local tmp = vim.fn.tempname() .. " realm % space"
local root = tmp .. "/sample"
local child = root .. "/provinces/tools/editor"
local outside = tmp .. "/sample-other"
local missing = root .. "/provinces/no-readme"
local unreadable = root .. "/provinces/unreadable"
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
file(child .. "/README.md")
file(missing .. "/MAP.md")
file(missing .. "/worktrees/main/README.md")
file(unreadable .. "/README.md")
local filereadable = vim.fn.filereadable
-- Deterministic even when the test user can bypass filesystem permissions.
vim.fn.filereadable = function(path)
	if path == unreadable .. "/README.md" then return 0 end
	return filereadable(path)
end
local function press(keys)
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "xt", false)
end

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
		data = { provinces = {
			{ address = "tools/editor", kind = "workspace", path = "provinces/tools/editor" },
			{ address = "no-readme", kind = "filesystem", path = "provinces/no-readme" },
			{ address = "unreadable", kind = "filesystem", path = "provinces/unreadable" },
		} }
		if mode == "bad-path" then data.provinces[1].path = "../escape" end
		if mode == "bad-kind" then data.provinces[1].kind = nil end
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
	vim.cmd.edit({ args = { child .. "/MAP.md" }, magic = { file = false } })
	local target, original = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
	local function check_browser(path)
		assert(files.get_explorer_state().anchor == path, "Browse requested root")
		assert(vim.api.nvim_win_get_buf(target) == original, "Underlying buffer is untouched")
		assert(vim.fn.getcwd() == cwd, "Browser preserves cwd")
		press("q")
		assert(files.get_explorer_state() == nil, "Default q closes browser")
		assert(vim.api.nvim_get_current_win() == target and vim.api.nvim_get_current_buf() == original, "q returns to original buffer")
	end
	vim.cmd("Realm root")
	check_browser(root)
	vim.cmd("Realm province tools/editor")
	check_browser(child)
	vim.cmd("Realm province")
	check_browser(child)
	vim.cmd("Realm tcd")
	assert(errors[#errors]:find("Mini Files", 1, true) and vim.fn.getcwd() == cwd, "No explorer: never guess cwd")
	assert(vim.deep_equal(vim.fn.getcompletion("Realm tc", "cmdline"), { "tcd" }))

	local checkout = missing .. "/worktrees/main"
	files.open(checkout, false)
	vim.cmd("Realm province")
	check_browser(missing) -- Explorer's province, not the underlying buffer's.
	local other_tab = vim.fn.tabpagenr()
	vim.cmd("tab split")
	vim.cmd.lcd({ args = { child }, magic = { file = false } })
	files.open(missing, false)
	files.set_branch({ missing, missing .. "/worktrees", checkout }, { depth_focus = 2 })
	press("\\c")
	press("<BS>")
	local explorer = files.get_explorer_state()
	assert(explorer.branch[explorer.depth_focus] == missing, "Backspace returns to the explorer's starting directory")
	press("q")
	assert(vim.fn.maparg("\\c", "n") == "", "Directory shortcut is local to Mini Files")
	assert(vim.fn.getcwd() == missing .. "/worktrees", "Adopt focused directory, not anchor or highlighted checkout")
	assert(vim.fn.haslocaldir(-1, 0) == 1 and vim.fn.getcwd(-1, other_tab) == cwd, "Only this tab adopts the directory")
	vim.cmd("tcd -")
	assert(vim.fn.getcwd() == child, "Native tcd - restores previous working directory")
	vim.cmd.tabclose()
	assert(vim.fn.getcwd() == cwd and vim.api.nvim_get_current_buf() == original)

	-- A buffer-local cwd wins over the tab cwd, even when Realm changes it.
	-- Use a disposable buffer/tab so its :bcd cannot leak into later tests.
	vim.cmd("tabnew")
	local scoped = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_name(scoped, tmp .. "/scoped")
	vim.cmd.bcd({ args = { outside }, magic = { file = false } })
	files.open(child, false)
	vim.cmd("Realm tcd")
	press("q")
	assert(vim.fn.getcwd() == outside, "Buffer-local bcd takes precedence over Realm tcd")
	assert(vim.fn.getcwd(-1, 0) == child, "Realm still updates the tab cwd under bcd")
	vim.cmd.enew()
	assert(vim.fn.getcwd() == child, "An unscoped buffer uses the adopted tab cwd")
	vim.api.nvim_set_current_buf(scoped)
	assert(vim.fn.getcwd() == outside, "Returning to the buffer restores its bcd")
	vim.cmd.tabclose()
	vim.api.nvim_buf_delete(scoped, { force = true })
	assert(vim.fn.getcwd() == cwd and vim.api.nvim_get_current_buf() == original)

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
	vim.cmd("Realm province")
	assert(errors[#errors]:find("not in a province", 1, true) and files.get_explorer_state() == nil)
	assert(vim.uv.fs_symlink(outside, root .. "/escape"))
	files.open(root .. "/escape", false)
	vim.cmd("Realm tcd")
	assert(errors[#errors]:find("outside", 1, true) and vim.fn.getcwd() == cwd, "Reject directories outside the realm")
	press("q")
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
	original = vim.api.nvim_get_current_buf()
	vim.fn.delete(missing .. "/MAP.md")
	vim.cmd("Realm province no-readme")
	check_browser(missing)
	assert(vim.fn.filereadable(missing .. "/README.md") == 0, "Browsing needs no README or MAP")
	vim.cmd("Realm province unknown")
	assert(errors[#errors]:find("Unknown province", 1, true))
	local source
	pick.start = function(opts) source = opts.source end
	press("<Space>fp")
	assert(source.items[1].text == "tools/editor" and source.items[1].path == child)
	local oldlist = vim.fn.getqflist({ all = 0 })
	source.choose_marked({ source.items[2], source.items[3] })
	assert(errors[#errors]:find("no-readme", 1, true) and errors[#errors]:find("unreadable", 1, true), "Omissions name addresses")
	assert(vim.deep_equal(vim.fn.getqflist({ all = 0 }), oldlist), "No readable README preserves list and history")
	source.choose_marked({})
	assert(vim.deep_equal(vim.fn.getqflist({ all = 0 }), oldlist), "Empty export preserves list")
	source.choose_marked(source.items)
	local exported_id = vim.fn.getqflist({ id = 0 }).id
	assert(exported_id ~= qfid, "Default marked choice creates a new quickfix list")
	local entries = vim.fn.getqflist()
	assert(#entries == 1 and vim.api.nvim_buf_get_name(entries[1].bufnr) == child .. "/README.md", "Export only readable province-root README, never MAP or project README")
	assert(entries[1].text == "tools/editor" and entries[1].lnum == 1, "Keep full address in native quickfix")
	vim.cmd.colder()
	assert(vim.deep_equal(vim.fn.getqflist({ all = 0 }), oldlist), "Previous quickfix list is retained")
	vim.cmd.cclose()
	vim.api.nvim_set_current_win(target)
	assert(vim.fn.getloclist(0, { id = 0 }).id == locid and vim.fn.getcwd() == cwd)
	assert(vim.fn.filereadable(missing .. "/README.md") == 0 and vim.fn.bufnr(missing .. "/README.md") == -1, "No missing README is created or opened")
	-- Exercise real filtering/Enter and mark/Alt-Enter, not just source callbacks.
	local preview_lines
	pick.start = function(opts)
		local preview = opts.source.preview
		opts.source.preview = function(buf, item)
			preview(buf, item)
			preview_lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		end
		return start(opts)
	end
	local function run_picker(query, keys)
		vim.schedule(function()
			pick.set_picker_query(vim.split(query, ""))
			vim.defer_fn(function()
				vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "t", false)
			end, 50)
		end)
		vim.cmd("Realm provinces")
	end
	run_picker("no-readme", "<CR>")
	assert(vim.wait(1000, function() return files.get_explorer_state() ~= nil end), "Enter opens Mini Files after picker closes")
	check_browser(missing)
	assert(preview_lines == nil, "Start with preview off")
	before = #calls
	run_picker("tools/editor", "<Tab><Tab><Esc>")
	assert(vim.deep_equal(preview_lines, {
		"Address: tools/editor", "Realm: sample", "Kind: workspace", "Path: provinces/tools/editor",
	}), "Tab previews Monarch metadata, not the README or a directory listing")
	assert(#calls == before + 2, "Preview needs no extra Monarch calls")
	run_picker("", "<C-x><C-n><C-x><M-CR>")
	entries = vim.fn.getqflist()
	assert(#entries == 1 and vim.api.nvim_buf_get_name(entries[1].bufnr) == child .. "/README.md", "Real marked export filters missing README")
	local exported = vim.fn.getqflist({ all = 0 })
	run_picker("no-readme", "<C-x><M-CR>")
	assert(vim.deep_equal(vim.fn.getqflist({ all = 0 }), exported), "Real all-missing export preserves list and history")
	vim.cmd.colder()
	assert(vim.fn.getqflist({ id = 0 }).id == exported_id, "Default handler appends without replacing earlier export")
	vim.cmd.colder()
	assert(vim.fn.getqflist({ id = 0 }).id == qfid, "Real marked export keeps old list history")
	vim.cmd.cclose()
	vim.api.nvim_set_current_win(target)
	assert(vim.fn.getcwd() == cwd and vim.fn.getloclist(0, { id = 0 }).id == locid)
	for _, broken in ipairs({ "missing-cli", "failed", "bad-json", "bad-path", "bad-kind" }) do
		mode = broken
		before = #errors
		vim.cmd("Realm root")
		assert(#errors == before + 1, "Visible failure: " .. broken)
		assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "), "Failed realm clears stale scope")
	end
	vim.env.MONARCH_REALM_ROOT = nil
	assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "))
end, debug.traceback)
vim.system, vim.notify, pick.start, vim.fn.filereadable = system, notify, start, filereadable
vim.env.MONARCH_REALM_ROOT = env
vim.fn.delete(tmp, "rf")
assert(ok, err)
print("Realm behavior checks passed")
