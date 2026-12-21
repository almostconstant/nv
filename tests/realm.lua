-- Synthetic files and CLI responses only; run through tests/config.sh.
local pick = require("mini.pick")
local files = require("mini.files")
local tmp = vim.fn.tempname() .. " realm % space"
local root = tmp .. "/sample"
local child = root .. "/provinces/tools/editor"
local outside = tmp .. "/sample-other"
local missing = root .. "/provinces/no-readme"
local unreadable = root .. "/provinces/unreadable"
local clone = child .. "/monarch/repo"
local worktree = child .. "/worktrees/main"
local system, notify, start = vim.system, vim.notify, pick.start
local env, landing = vim.env.MONARCH_REALM_ROOT, vim.g.realm_landing_file
local realm, calls, errors, mode, cancelled
local held, level, after_list
local cwd = vim.fn.getcwd()

local function file(path)
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	vim.fn.writefile({ "# Synthetic map" }, path)
end

local function fixture()
	file(root .. "/MAP.md")
	file(child .. "/MAP.md")
	file(root .. "/provinces/root/MAP.md")
	file(root .. "/provinces/province/sub/MAP.md")
	file(child .. "/notes/100% ready.md")
	file(outside .. "/MAP.md")
	file(child .. "/README.md")
	file(child .. "/src/main.lua")
	vim.fn.mkdir(root .. "/.git", "p") -- The realm's repo must not win over the province.
	vim.fn.mkdir(clone .. "/.git", "p")
	vim.fn.mkdir(worktree, "p")
	vim.fn.writefile({ "gitdir: " .. child .. "/.repo.git/worktrees/main" }, worktree .. "/.git")
	for _, checkout in ipairs({ clone, worktree }) do file(checkout .. "/src/main.lua") end
	file(missing .. "/worktrees/main/README.md")
	file(unreadable .. "/README.md")
end

local filereadable = vim.fn.filereadable
-- Deterministic even when the test user can bypass filesystem permissions.
vim.fn.filereadable = function(path)
	if path == unreadable .. "/README.md" or path == child .. "/notes/private" then return 0 end
	return filereadable(path)
end
local function press(keys)
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "xt", false)
end

vim.notify = function(message, severity) table.insert(errors, message); level = severity end
local function run(command)
	local before = #errors
	vim.cmd(command)
	assert(vim.wait(1000, function() return #errors > before end), command .. " produced no feedback")
end
vim.system = function(argv, opts, callback)
	if argv[1] ~= "monarch" then return system(argv, opts, callback) end
	table.insert(calls, argv)
	assert(opts.env.MONARCH_REALM_ROOT == root and opts.text, "Explicit editor-host realm environment")
	assert(argv[1] == "monarch" and #argv == 3, "Argv invocation, no shell")
	if mode == "missing-cli" then error("ENOENT: monarch") end
	local data
	if argv[2] == "context" then
		assert(argv[3] == "realm")
		data = { realm = { root = root, id = after_list and "late" or "sample" } }
	else
		assert(argv[2] == "province" and argv[3] == "list")
		data = { provinces = {
			{ address = "tools/editor", kind = "workspace", path = "provinces/tools/editor" },
			{ address = "no-readme", kind = "filesystem", path = "provinces/no-readme" },
			{ address = "unreadable", kind = "filesystem", path = "provinces/unreadable" },
			{ address = "root", kind = "filesystem", path = "provinces/root" },
			{ address = "province/sub", kind = "filesystem", path = "provinces/province/sub" },
		} }
		if mode == "alias" then
			table.insert(data.provinces, { address = "alias", kind = "filesystem", path = "provinces/alias" })
		end
		if mode == "bad-path" then data.provinces[1].path = "../escape" end
		if mode == "bad-kind" then data.provinces[1].kind = nil end
	end
	assert(opts.timeout and opts.timeout > 0, "Bound CLI reads")
	local result = { code = 0, stdout = mode == "bad-json" and "not json" or vim.json.encode({ ok = true, data = data }) }
	if mode == "failed" then result = { code = 1, stderr = "private stderr sentinel" } end
	if mode == "timeout" then result = { code = 124, stderr = "" } end
	if mode == "hold" then
		held = callback
		return { close = function(_, closed) cancelled = cancelled + 1; closed() end }
	end
	vim.schedule(function()
		callback(result)
		if argv[2] == "province" and after_list then
			-- Run after the task resumes on the editor loop, before its scheduled publication.
			vim.schedule(after_list)
			after_list = nil
		end
	end)
end

-- A marker runs behind callbacks already in the editor queue.
local function drain()
	local done = false
	vim.schedule(function() done = true end)
	assert(vim.wait(1000, function() return done end), "Editor queue did not drain")
end

local function late_failure(result)
	local callback = assert(held)
	held = nil
	callback(result)
	drain() -- read_json resumes from await(vim.schedule).
	drain() -- Its scheduled on_complete has now had a turn, even for a discarded result.
end

local function before_publish(command, interrupt)
	local done = false
	after_list = function()
		interrupt()
		vim.schedule(function() done = true end) -- Behind the publication callback.
	end
	vim.cmd(command)
	assert(vim.wait(1000, function() return done end), command .. " did not finish")
end

local function opens(command, path)
	vim.cmd(command)
	assert(vim.wait(1000, function() return vim.api.nvim_buf_get_name(0) == path end),
		command .. " left " .. vim.api.nvim_buf_get_name(0) .. ": " .. (errors[#errors] or ""))
end

local function rejected(command)
	local layout, tabs, buf = vim.fn.winlayout(), vim.api.nvim_list_tabpages(), vim.api.nvim_get_current_buf()
	run(command)
	assert(level == vim.log.levels.ERROR and vim.deep_equal(layout, vim.fn.winlayout())
		and vim.deep_equal(tabs, vim.api.nvim_list_tabpages()) and vim.api.nvim_get_current_buf() == buf, command)
end

local function seed_lists()
	vim.fn.setqflist({}, " ", { title = "keep me", items = { { filename = outside .. "/MAP.md", lnum = 1 } } })
	local qfid = vim.fn.getqflist({ id = 0 }).id
	vim.fn.setloclist(0, {}, " ", { title = "keep local", items = { { filename = outside .. "/MAP.md", lnum = 1 } } })
	local locid = vim.fn.getloclist(0, { id = 0 }).id
	return qfid, locid
end

local function check_browser(path, target, original)
	assert(files.get_explorer_state().anchor == path, "Browse requested root")
	assert(vim.api.nvim_win_get_buf(target) == original, "Underlying buffer is untouched")
	assert(vim.fn.getcwd() == cwd, "Browser preserves cwd")
	press("q")
	assert(files.get_explorer_state() == nil, "Default q closes browser")
	assert(vim.api.nvim_get_current_win() == target and vim.api.nvim_get_current_buf() == original, "q returns to original buffer")
end

local function check_log(expected)
	local log = table.concat(vim.fn.readfile(vim.fn.stdpath("log") .. "/nv-realm.log"), "\n")
	assert(log:find(expected, 1, true), log)
	assert(not log:find(tmp, 1, true) and not log:find("private stderr sentinel", 1, true) and not log:find("tools/editor", 1, true), "Keep context out of persistent logs")
end

local function maps()
	file(missing .. "/MAP.md")
	local map, home = child .. "/MAP.md", root .. "/MAP.md"
	vim.cmd.tabnew()
	local tab, win = vim.fn.tabpagenr(), vim.api.nvim_get_current_win()
	local qfid, locid = seed_lists()
	vim.cmd.tcd({ args = { outside }, magic = { file = false } })
	vim.cmd.edit({ args = { worktree .. "/src/main.lua" }, magic = { file = false } })
	opens("Realm", map)
	assert(vim.api.nvim_get_current_win() == win, "Plain Realm edits in place")
	local before = #calls
	for line, matches in pairs({
		["vertical Realm tools/"] = { "tools/editor" }, ["tab Realm /tools/"] = { "/tools/editor" },
		["horizontal Realm province tools/"] = { "tools/editor" }, ["Realm root "] = {},
		["Realm tools/editor "] = {}, ["Realm province tools/editor "] = {}, ["Realm tcd root "] = {},
	}) do assert(vim.deep_equal(vim.fn.getcompletion(line, "cmdline"), matches), line) end
	local prefix = "belowright vertical Realm /to"
	assert(vim.deep_equal(realm.complete("/to", prefix .. " extra", #prefix), { "/tools/editor" }))
	assert(#calls == before, "Completion is cache only")
	opens("Realm /", home)
	opens("Realm tools/editor", map)
	opens("Realm /root", root .. "/provinces/root/MAP.md")
	opens("Realm province/sub", root .. "/provinces/province/sub/MAP.md")
	local alias = root .. "/provinces/alias"
	mode = "alias"
	for _, destination in ipairs({ root, child }) do
		assert(vim.uv.fs_symlink(destination, alias))
		rejected("vertical Realm alias")
		assert(#vim.fn.getcompletion("Realm province ", "cmdline") == 0
			and realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "), "Aliased registration invalidates the whole cache")
		assert(vim.uv.fs_unlink(alias))
	end
	mode = "ok"
	vim.g.realm_landing_file = "notes/100% ready.md"
	opens("Realm /tools/editor", child .. "/notes/100% ready.md")
	file(child .. "/notes/private")
	assert(vim.uv.fs_symlink(home, child .. "/escape"))
	for _, name in ipairs({ "", false, map, "notes/../MAP.md", "notes", "notes/private", "escape", "absent" }) do
		vim.g.realm_landing_file = name
		rejected("vertical Realm tools/editor")
	end
	vim.g.realm_landing_file = nil
	for _, args in ipairs({ "//root", "tools//editor", "tools/", "../tools", "tools", "province /root", "root x", "/ extra", "tools/editor x", "unreadable" }) do
		rejected("tab Realm " .. args)
	end
	assert(not vim.uv.fs_stat(child .. "/absent") and not vim.uv.fs_stat(unreadable .. "/MAP.md"))
	vim.cmd.edit({ args = { child .. "/not-created/new.lua" }, magic = { file = false } })
	opens("Realm", map)
	assert(not vim.uv.fs_stat(child .. "/not-created"))
	vim.cmd.lcd({ args = { child }, magic = { file = false } })
	vim.cmd.edit({ args = { outside .. "/MAP.md" }, magic = { file = false } })
	local resolve = vim.fn.resolve
	vim.fn.resolve = function(path)
		if path == outside .. "/MAP.md" then error("cannot resolve") end
		return resolve(path)
	end
	rejected("Realm")
	assert(errors[#errors]:find("Cannot resolve current file", 1, true))
	opens("Realm /", home)
	vim.cmd.edit({ args = { outside .. "/MAP.md" }, magic = { file = false } })
	opens("Realm tools/editor", map)
	vim.fn.resolve = resolve
	vim.cmd.edit({ args = { outside .. "/MAP.md" }, magic = { file = false } })
	opens("Realm", home) -- Named outside file beats province lcd.
	vim.cmd.enew()
	local getcwd = vim.fn.getcwd
	vim.fn.getcwd = function() return tmp .. "/absent-cwd" end
	rejected("Realm")
	assert(errors[#errors]:find("Cannot resolve working directory", 1, true))
	opens("Realm /tools/editor", map)
	vim.fn.getcwd = getcwd
	vim.cmd.enew()
	vim.cmd.bcd({ args = { missing }, magic = { file = false } })
	assert(vim.fn.getcwd() == missing and vim.fn.getcwd(-1, tab) == outside)
	opens("Realm", missing .. "/MAP.md")
	vim.cmd.enew()
	opens("Realm", map) -- Window cwd beats the tab cwd.
	vim.cmd.edit({ args = { child .. "/src/main.lua" }, magic = { file = false } })
	local original, hidden = vim.api.nvim_get_current_buf(), vim.o.hidden
	vim.o.hidden = false
	vim.api.nvim_buf_set_lines(0, -1, -1, false, { "-- unsaved map test" })
	rejected("Realm /")
	vim.o.hidden = hidden
	assert(vim.bo.modified and vim.api.nvim_get_current_win() == win, "Honor native nohidden")
	for command, axis in pairs({ ["leftabove vertical Realm /"] = "row", ["aboveleft horizontal Realm /"] = "col" }) do
		opens(command, home)
		local layout = vim.fn.winlayout()
		assert(layout[1] == axis and layout[2][1][2] == vim.api.nvim_get_current_win(), command)
		assert(vim.api.nvim_win_get_buf(win) == original and vim.bo[original].modified)
		vim.cmd.close()
	end
	opens("tab Realm /", home)
	assert(vim.fn.tabpagenr() == tab + 1 and vim.fn.getcwd(-1, tab) == outside, "Preserve originating tab cwd")
	vim.cmd.tabclose()
	assert(vim.fn.getcwd() == child and vim.fn.getcwd(-1, tab) == outside and vim.bo.modified)
	assert(vim.fn.getloclist(win, { id = 0 }).id == locid, "Maps preserve the navigation window's location list")
	vim.cmd.edit({ bang = true })
	vim.cmd.tabclose()
	assert(vim.fn.getqflist({ id = 0 }).id == qfid and vim.fn.getcwd() == cwd, "Maps preserve quickfix and cwd")
end

local function browsing_and_cwd()
	local qfid, locid = seed_lists()
	local other_tab = vim.fn.tabpagenr()
	vim.cmd.edit({ args = { child .. "/MAP.md" }, magic = { file = false } })
	local target, original = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
	run("Realm root")
	check_browser(root, target, original)
	local resolve = vim.fn.resolve
	vim.fn.resolve = function(path)
		if path == child .. "/MAP.md" then error("cannot resolve") end
		return resolve(path)
	end
	run("Realm province tools/editor")
	vim.fn.resolve = resolve
	assert(level == vim.log.levels.INFO and errors[#errors]:find("Browsing province tools/editor", 1, true))
	check_browser(child, target, original)
	run("Realm province")
	check_browser(child, target, original)
	vim.cmd("tab split")
	vim.cmd.edit({ args = { child .. "/README.md" }, magic = { file = false } })
	local preload = package.preload["mini.files"]
	package.loaded["mini.files"], package.preload["mini.files"] = nil, function() error("Mini Files is not installed") end
	local before = #calls
	vim.cmd("Realm tcd")
	package.loaded["mini.files"], package.preload["mini.files"] = files, preload
	assert(errors[#errors] == "Realm: Tab working directory: " .. child and #calls == before)
	assert(vim.fn.systemlist("pwd -P")[1] == child, "External commands use the province cwd without an explorer")
	local province_buf = vim.api.nvim_get_current_buf()
	vim.cmd.edit({ args = { root .. "/MAP.md" }, magic = { file = false } })
	local root_buf = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(root_buf, -1, -1, false, { "Unsaved realm notes" })
	before = #calls
	vim.cmd("Realm tcd")
	assert(vim.fn.getcwd() == root and vim.fn.getcwd(-1, 0) == root, "A realm-root file adopts the realm root from a province cwd")
	assert(level == vim.log.levels.INFO and #calls == before, "Root-file adoption uses cached editor-host metadata")
	assert(vim.api.nvim_get_current_buf() == root_buf and vim.bo.modified, "Root-file adoption preserves the current buffer and unsaved edits")
	assert(vim.api.nvim_buf_is_loaded(province_buf), "Root-file adoption preserves the province buffer")
	assert(vim.fn.getcwd(-1, other_tab) == cwd and vim.api.nvim_win_get_buf(target) == original, "Root-file adoption leaves the other tab's cwd and buffer untouched")
	vim.cmd.undo() -- Discard the test edit without reloading the Markdown buffer.
	vim.cmd("tcd -")
	assert(vim.fn.getcwd() == child, "Root-file adoption retains native cwd history")
	for _, checkout in ipairs({ clone, worktree }) do
		vim.cmd.edit({ args = { checkout .. "/src/main.lua" }, magic = { file = false } })
		vim.cmd("Realm tcd")
		assert(vim.fn.getcwd() == checkout, "Use the checkout containing the file, not its parent repo or shared gitdir")
	end
	vim.cmd.edit({ args = { child .. "/src/main.lua" }, magic = { file = false } })
	vim.cmd.tcd({ args = { outside }, magic = { file = false } })
	vim.api.nvim_buf_set_lines(0, -1, -1, false, { "-- unsaved" })
	vim.cmd("Realm tcd")
	assert(vim.fn.getcwd() == child and vim.bo.modified, "A nested file selects the province root without saving")
	press("<Space>e")
	assert(files.get_explorer_state().anchor == child, "Navigator starts in the adopted cwd, not the nested file's parent")
	press("q")
	vim.cmd.edit({ bang = true }) -- Discard the test edit.
	vim.cmd("terminal pwd -P")
	local function terminal_output() return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false)) end
	assert(vim.wait(1000, function() return terminal_output():find(child, 1, true) end), "Terminal cwd: " .. terminal_output())
	vim.cmd.tabclose()
	assert(vim.fn.getcwd() == cwd and vim.api.nvim_get_current_buf() == original, "Other tab stays put")
	assert(not vim.tbl_contains(vim.fn.getcompletion("Realm ", "cmdline"), "terminal"))
	assert(vim.deep_equal(vim.fn.getcompletion("Realm tc", "cmdline"), { "tcd" }))
	assert(vim.deep_equal(vim.fn.getcompletion("Realm tcd r", "cmdline"), { "root" }))
	vim.cmd.tabnew()
	vim.cmd("Realm tcd root")
	assert(vim.fn.getcwd() == root and not files.get_explorer_state(), "Explicit root needs neither a file nor an explorer")
	vim.cmd("tcd -")
	assert(vim.fn.getcwd() == cwd, "Native history restores the previous cwd")
	vim.cmd("Realm tcd root extra")
	assert(level == vim.log.levels.ERROR and vim.fn.getcwd() == cwd, "Reject extra arguments")
	vim.cmd.tabclose()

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
	local winbar = " %<%{v:lua.require'realm'.path()} %m"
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
	vim.cmd("Realm tcd")
	assert(level == vim.log.levels.ERROR and vim.fn.getcwd() == cwd, "An unrelated regular file cannot set the tab cwd")
	run("Realm province")
	assert(errors[#errors]:find("not in a province", 1, true) and files.get_explorer_state() == nil)
	assert(vim.uv.fs_symlink(outside, root .. "/escape"))
	files.open(root .. "/escape", false)
	vim.cmd("Realm tcd")
	assert(errors[#errors]:find("outside", 1, true) and vim.fn.getcwd() == cwd, "Reject directories outside the realm")
	press("q")
	vim.cmd.edit({ args = { root .. "/escape/missing/new.lua" }, magic = { file = false } })
	assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "), "Symlink escape has normal path")
	vim.cmd("Realm tcd")
	assert(errors[#errors]:find("not in a province", 1, true) and vim.fn.getcwd() == cwd, "File outside the realm cannot set cwd")
	assert(vim.uv.fs_symlink(child, tmp .. "/alias"))
	vim.cmd.edit({ args = { tmp .. "/alias/missing/new.lua" }, magic = { file = false } })
	assert(realm.path() == "sample › tools/editor › missing › new.lua", "Resolve symlinks above missing parents")
	vim.bo.buftype = "nofile"
	assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "), "Do not retain a stale label on buftype change")
	vim.bo.buftype = ""
	assert(realm.path() == "sample › tools/editor › missing › new.lua", "Restored file buffer has its label")
	vim.cmd.enew()
	assert(realm.path() == "", "Unnamed buffer has no realm label")
	vim.bo.buftype = "nofile"
	vim.api.nvim_buf_set_name(0, child .. "/scratch")
	assert(not realm.path():find("tools/editor", 1, true), "Special buffer has normal winbar")
	vim.cmd("Realm tcd")
	assert(errors[#errors]:find("Open a file", 1, true) and vim.fn.getcwd() == cwd, "Do not infer a province from a special buffer name")
end

local function explorer()
	local qfid, locid = seed_lists()
	file(missing .. "/MAP.md")
	vim.cmd.edit({ args = { child .. "/MAP.md" }, magic = { file = false } })
	local target, original = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
	local checkout = missing .. "/worktrees/main"
	files.open(checkout, false)
	rejected("vertical Realm unreadable")
	assert(files.get_explorer_state(), "Invalid map must not dismiss the explorer")
	local close, asked = files.close, false
	files.close = function() asked = true; return false end
	before_publish("Realm", function() files.set_branch({ missing, missing .. "/worktrees", checkout }, { depth_focus = 1 }) end)
	assert(not asked and files.get_explorer_state(), "Changed explorer focus prevents closing")
	before_publish("Realm /", function() files.set_branch({ missing, missing .. "/worktrees", checkout }, { depth_focus = 3 }) end)
	assert(not asked and files.get_explorer_state(), "Explicit destinations still guard explorer focus")
	vim.cmd("Realm")
	assert(vim.wait(1000, function() return asked end))
	assert(files.get_explorer_state() and vim.api.nvim_win_get_buf(target) == original, "Respect refused closure")
	files.close = close
	opens("Realm", missing .. "/MAP.md")
	assert(not files.get_explorer_state() and vim.api.nvim_get_current_win() == target, "Focused directory beats underlying file")
	vim.api.nvim_set_current_buf(original)
	vim.g.realm_landing_file = "temporary.md"
	file(missing .. "/temporary.md")
	files.open(checkout, false)
	files.close = function()
		assert(close())
		vim.fn.delete(missing .. "/temporary.md")
		return true
	end
	run("vertical Realm")
	files.close = close
	assert(level == vim.log.levels.ERROR and vim.api.nvim_get_current_buf() == original and vim.fn.winlayout()[1] == "leaf",
		"Revalidate after closing before splitting")
	vim.g.realm_landing_file = nil
	files.open(checkout, false)
	files.close = function()
		assert(close())
		vim.cmd.enew()
		return true
	end
	vim.cmd("Realm")
	assert(vim.wait(1000, function() return not files.get_explorer_state() end))
	files.close = close
	assert(vim.api.nvim_buf_get_name(0) == "", "Changed target buffer prevents the edit after close")
	vim.api.nvim_set_current_buf(original)
	vim.cmd("tab split")
	files.open(checkout, false)
	files.close = function()
		assert(close())
		vim.cmd("Realm tcd root")
		return true
	end
	local before = #calls
	run("vertical Realm")
	files.close = close
	assert(#calls == before + 2 and vim.fn.getcwd(-1, 0) == root and vim.api.nvim_get_current_buf() == original
		and vim.fn.winlayout()[1] == "leaf", "Warm tcd during normal close supersedes the pending split")
	vim.cmd.tabclose()
	files.open(checkout, false)
	run("Realm province")
	check_browser(missing, target, original) -- Explorer's province, not the underlying buffer's.
	local other_tab = vim.fn.tabpagenr()
	vim.cmd("tab split")
	vim.cmd.lcd({ args = { child }, magic = { file = false } })
	files.open(missing, false)
	files.set_branch({ missing, missing .. "/worktrees", checkout }, { depth_focus = 2 })
	before = #calls
	press("\\c")
	assert(#calls == before and errors[#errors] == "Realm: Tab working directory: " .. missing .. "/worktrees")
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
	assert(vim.fn.getqflist({ id = 0 }).id == qfid and vim.fn.getloclist(0, { id = 0 }).id == locid,
		"Explorer navigation preserves quickfix and location lists")
end

local function picker()
	local qfid, locid = seed_lists()
	vim.cmd.edit({ args = { root .. "/MAP.md" }, magic = { file = false } })
	local target, original = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
	run("Realm province no-readme")
	check_browser(missing, target, original)
	assert(not vim.uv.fs_stat(missing .. "/README.md") and not vim.uv.fs_stat(missing .. "/MAP.md"),
		"Browsing needs no README or MAP")
	run("Realm province unknown")
	assert(errors[#errors]:find("Unknown province", 1, true))
	local source
	vim.g.realm_landing_file = "notes/100% ready.md"
	pick.start = function(opts) source = opts.source end
	press("<Space>fp")
	assert(vim.wait(1000, function() return source ~= nil end))
	assert(source.items[1].text == "tools/editor" and source.items[1].path == child)
	local oldlist = vim.fn.getqflist({ all = 0 })
	source.choose_marked({ source.items[2], source.items[3] })
	assert(level == vim.log.levels.WARN and errors[#errors]:find("no-readme", 1, true) and errors[#errors]:find("unreadable", 1, true), "Omissions name addresses")
	assert(vim.deep_equal(vim.fn.getqflist({ all = 0 }), oldlist), "No readable README preserves list and history")
	source.choose_marked({})
	assert(vim.deep_equal(vim.fn.getqflist({ all = 0 }), oldlist), "Empty export preserves list")
	source.choose_marked(source.items)
	assert(vim.wait(1000, function() return vim.fn.getqflist({ winid = 0 }).winid ~= 0 end), "Wait for Mini Pick's scheduled copen")
	local exported_id = vim.fn.getqflist({ id = 0 }).id
	assert(exported_id ~= qfid, "Default marked choice creates a new quickfix list")
	local entries = vim.fn.getqflist()
	assert(#entries == 1 and vim.api.nvim_buf_get_name(entries[1].bufnr) == child .. "/README.md", "Export only readable province-root README, never MAP or project README")
	assert(entries[1].text == "tools/editor" and entries[1].lnum == 1, "Keep full address in native quickfix")
	vim.g.realm_landing_file = nil
	vim.cmd.colder()
	assert(vim.fn.getqflist({ id = 0 }).id == oldlist.id and vim.deep_equal(vim.fn.getqflist(), oldlist.items), "Previous quickfix list is retained")
	vim.cmd.cclose()
	vim.api.nvim_set_current_win(target)
	assert(vim.fn.getloclist(0, { id = 0 }).id == locid and vim.fn.getcwd() == cwd)
	assert(vim.fn.filereadable(missing .. "/README.md") == 0 and vim.fn.bufnr(missing .. "/README.md") == -1, "No missing README is created or opened")
	local preview = vim.api.nvim_create_buf(false, true)
	source.preview(preview, source.items[1])
	assert(vim.deep_equal(vim.api.nvim_buf_get_lines(preview, 0, -1, false), {
		"Address: tools/editor", "Realm: sample", "Kind: workspace", "Path: provinces/tools/editor",
	}), "Preview province metadata")
	vim.api.nvim_buf_delete(preview, { force = true })
	source.choose(source.items[2])
	assert(vim.wait(1000, function() return files.get_explorer_state() ~= nil end), "Open the selected province")
	check_browser(missing, target, original)
	check_log("[WARN] Missing")

	-- A deferred choice must expire immediately, not only when the next cache publishes.
	local function supersede_choice(command)
		source.choose(source.items[2])
		vim.cmd(command)
		drain() -- Behind the deferred picker choice.
		assert(not files.get_explorer_state(), command .. " supersedes choice")
	end
	supersede_choice("Realm tcd root")
	assert(vim.fn.getcwd() == root)
	vim.cmd("tcd -")
	source = nil
	vim.cmd("Realm provinces")
	assert(vim.wait(1000, function() return source ~= nil end))
	-- The old task must neither open UI nor overwrite a newer successful refresh.
	mode = "hold"
	supersede_choice("Realm root")
	assert(held and files.get_explorer_state() == nil, "Command returned while CLI was pending")
	mode = "ok"
	run("Realm province tools/editor")
	local before = #errors
	late_failure({ code = 1, stderr = "obsolete failure" })
	assert(#errors == before, "Superseded failure is silent")
	check_browser(child, target, original)
	assert(realm.path() == "sample › MAP.md", "Superseded failures do not clear current scope")
end

local function ownership_and_errors()
	vim.env.MONARCH_REALM_ROOT = nil
	local before = #calls
	vim.cmd("Realm root")
	assert(#calls == before and errors[#errors]:find("MONARCH_REALM_ROOT"), "No realm autodiscovery")
	vim.env.MONARCH_REALM_ROOT = root
	vim.cmd.tabnew()
	local win = vim.api.nvim_get_current_win()
	vim.cmd.edit({ args = { worktree .. "/src/main.lua" }, magic = { file = false } })
	mode = "hold"
	vim.cmd.runtime("plugin/realm.lua")
	assert(held and #calls == before + 1, "Selected startup begins a refresh")
	mode = "ok"
	opens("Realm", child .. "/MAP.md")
	assert(cancelled == 1 and vim.api.nvim_get_current_win() == win, "Command supersedes startup and edits in place")
	before = #errors
	late_failure({ code = 1, stderr = "obsolete startup" })
	assert(#errors == before, "Superseded startup is silent")

	vim.cmd.edit({ args = { child .. "/src/main.lua" }, magic = { file = false } })
	local original = vim.api.nvim_get_current_buf()
	-- Even a completed task can lose ownership before its publication callback runs.
	for _, response in ipairs({ "ok", "bad-kind" }) do
		mode = response
		local count, messages = #calls, #errors
		before_publish("Realm /", function() vim.cmd("Realm tcd root") end)
		assert(#calls == count + 2 and #errors == messages + 1 and vim.fn.getcwd() == root)
		assert(vim.api.nvim_get_current_buf() == original and realm.path() == "sample › tools/editor › src › main.lua",
			"Warm tcd defeats scheduled " .. response)
	end
	before = #errors
	local cancellations = cancelled
	mode = "hold"
	vim.cmd("Realm /")
	vim.cmd("Realm tcd")
	assert(cancelled == cancellations + 1 and vim.fn.getcwd() == child, "Warm tcd cancels running work")
	mode = "ok"
	late_failure({ code = 124 })
	assert(#errors == before + 1 and vim.api.nvim_get_current_buf() == original, "Cancelled timeout is silent")

	before = #errors
	vim.cmd.enew()
	vim.api.nvim_buf_set_name(0, child .. "/new.lua")
	local buf = vim.api.nvim_get_current_buf()
	before_publish("Realm", function() vim.api.nvim_buf_set_name(buf, child .. "/renamed.lua") end)
	assert(vim.api.nvim_get_current_buf() == buf and #errors == before, "Rename blocks a stale edit")
	assert(realm.path() == "late › tools/editor › renamed.lua", "Stale source still publishes current metadata")
	before_publish("Realm /", function() vim.api.nvim_buf_set_name(buf, child .. "/again.lua") end)
	assert(vim.api.nvim_get_current_buf() == buf, "Explicit destinations still guard raw name changes")
	vim.cmd.enew()
	before_publish("Realm", function() vim.cmd.tcd({ args = { outside }, magic = { file = false } }) end)
	assert(vim.api.nvim_buf_get_name(0) == "", "Changed effective cwd blocks a stale edit")
	before_publish("Realm /", function() vim.env.MONARCH_REALM_ROOT = nil end)
	vim.env.MONARCH_REALM_ROOT = root
	assert(#vim.fn.getcompletion("Realm province ", "cmdline") == 0 and vim.api.nvim_buf_get_name(0) == "",
		"Deselection discards scheduled metadata and edit")
	local redraw = vim.cmd.redrawstatus
	for _, response in ipairs({ "ok", "bad-kind" }) do
		mode = response
		before_publish("Realm /", function()
			vim.cmd.redrawstatus = function(opts)
				vim.cmd.redrawstatus = redraw
				redraw(opts)
				vim.env.MONARCH_REALM_ROOT = nil
			end
		end)
		assert(not vim.env.MONARCH_REALM_ROOT, "Redraw hook ran")
		vim.env.MONARCH_REALM_ROOT = root
		assert(#vim.fn.getcompletion("Realm province ", "cmdline") == 0 and vim.api.nvim_buf_get_name(0) == ""
			and #errors == before, "Redraw deselection discards " .. response .. " silently")
	end
	mode = "ok"
	vim.cmd.runtime("plugin/realm.lua")
	assert(vim.wait(1000, function() return #vim.fn.getcompletion("Realm province ", "cmdline") > 0 end))
	assert(vim.api.nvim_get_current_win() == win and vim.api.nvim_buf_get_name(0) == "" and #errors == before,
		"Selected startup refreshes quietly without opening UI")
	vim.cmd.tabclose()

	vim.cmd.edit({ args = { root .. "/MAP.md" }, magic = { file = false } })
	mode = "hold"
	vim.cmd("Realm root")
	vim.cmd("tabnew")
	vim.cmd.edit({ args = { child .. "/MAP.md" }, magic = { file = false } })
	mode = "ok"
	before = #errors
	held({ code = 0, stdout = vim.json.encode({ ok = true, data = { realm = { root = root, id = "updated" } } }) })
	assert(vim.wait(1000, function() return realm.path() == "updated › tools/editor › MAP.md" end), "Publish metadata without stealing focus")
	assert(not files.get_explorer_state() and #errors == before, "Late success cannot open UI over another tab")
	vim.cmd.tabclose()
	mode = "hold"
	vim.cmd("Realm root")
	before = #errors
	vim.env.MONARCH_REALM_ROOT = nil
	local count = #calls
	assert(#vim.fn.getcompletion("Realm province ", "cmdline") == 0 and #calls == count, "Completion does not call Monarch")
	late_failure({ code = 124 })
	assert(#errors == before and not files.get_explorer_state(), "Discard late result from a deselected realm")
	vim.env.MONARCH_REALM_ROOT = root
	local root_buf = vim.api.nvim_get_current_buf()
	local unscoped = vim.fn.expand("%:~:."):gsub("/", " › ")
	for _, broken in ipairs({ "missing-cli", "failed", "timeout", "bad-json", "bad-path", "bad-kind" }) do
		before = #errors
		mode = "ok"
		vim.cmd.runtime("plugin/realm.lua")
		assert(vim.wait(1000, function() return realm.path() == "sample › MAP.md" end), "Warm scope before " .. broken)
		mode = broken
		run("Realm root")
		assert(#errors == before + 1 and level == vim.log.levels.ERROR, "Visible failure: " .. broken)
		if broken == "missing-cli" then assert(errors[#errors]:find("Could not start monarch context realm", 1, true), errors[#errors]) end
		if broken == "timeout" then assert(errors[#errors]:find("monarch context realm timed out", 1, true), errors[#errors]) end
		if broken == "failed" then assert(errors[#errors]:find("private stderr sentinel", 1, true)) end
		assert(vim.api.nvim_get_current_buf() == root_buf and realm.path() == unscoped, "Clear scope after " .. broken)
	end
	mode = "ok"
	local checkout = missing .. "/worktrees/main"
	vim.cmd("tab split")
	files.open(checkout, false)
	before = #errors
	press("\\c")
	assert(vim.wait(1000, function() return #errors == before + 2 end) and vim.fn.getcwd() == cwd, "Cold cache never applies a delayed cwd change")
	press("\\c")
	press("q")
	assert(vim.fn.getcwd() == checkout and errors[#errors] == "Realm: Tab working directory: " .. checkout)
	vim.cmd.tabclose()
	check_log("[ERROR] monarch context realm timed out")
	vim.env.MONARCH_REALM_ROOT = nil
	assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "))
end

local scenario_name
local function scenario(name, check)
	scenario_name = name
	calls, errors, mode, cancelled = {}, {}, "ok", 0
	held, level, after_list = nil, nil, nil
	pick.start = start
	vim.env.MONARCH_REALM_ROOT, vim.g.realm_landing_file = nil, nil
	fixture()
	-- A disposable tab isolates the window, buffer, local directories and cwd history.
	vim.cmd.tabnew()
	local tab = vim.api.nvim_get_current_tabpage()
	vim.cmd.tcd({ args = { cwd }, magic = { file = false } })
	-- Re-register the real command and autocmds against a fresh module and cold cache.
	package.loaded.realm = nil
	vim.cmd.runtime("plugin/realm.lua")
	realm = require("realm")
	assert(#calls == 0 and #errors == 0, "Unselected startup only registers Realm")
	vim.env.MONARCH_REALM_ROOT = root

	check()
	assert(vim.api.nvim_get_current_tabpage() == tab and vim.fn.winlayout()[1] == "leaf", "Unexpected layout")
	assert(not files.get_explorer_state(), "Explorer left open")
	vim.cmd.tabclose()
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.startswith(vim.api.nvim_buf_get_name(buf), tmp .. "/") then vim.api.nvim_buf_delete(buf, {}) end
	end
	assert(vim.fn.getcwd() == cwd, "Scenario changed the original cwd")
	assert(vim.v.errmsg == "", vim.v.errmsg)
	assert(vim.fn.delete(tmp, "rf") == 0, "Could not remove synthetic Realm")
end

local ok, err = xpcall(function()
	scenario("maps", maps)
	scenario("browsing, cwd and winbar", browsing_and_cwd)
	scenario("Mini Files explorer", explorer)
	scenario("picker and README export", picker)
	scenario("async ownership and errors", ownership_and_errors)
end, debug.traceback)
vim.system, vim.notify, pick.start, vim.fn.filereadable = system, notify, start, filereadable
vim.env.MONARCH_REALM_ROOT, vim.g.realm_landing_file = env, landing
if not ok then
	vim.fn.delete(tmp, "rf")
	error("Realm " .. scenario_name .. ": " .. tostring(err), 0)
end
print("Realm behavior checks passed")
