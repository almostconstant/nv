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
local held, level
local cwd = vim.fn.getcwd()
local function file(path)
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	vim.fn.writefile({ "# Synthetic map" }, path)
end
file(root .. "/MAP.md")
file(child .. "/MAP.md")
file(outside .. "/MAP.md")
file(child .. "/README.md")
file(child .. "/src/main.lua")
vim.fn.mkdir(root .. "/.git", "p") -- The realm's repo must not win over the province.
local clone = child .. "/monarch/repo"
local worktree = child .. "/worktrees/main"
vim.fn.mkdir(clone .. "/.git", "p")
vim.fn.mkdir(worktree, "p")
vim.fn.writefile({ "gitdir: " .. child .. "/.repo.git/worktrees/main" }, worktree .. "/.git")
for _, checkout in ipairs({ clone, worktree }) do file(checkout .. "/src/main.lua") end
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
	assert(opts.timeout == 3000, "Bound CLI reads")
	local result = { code = 0, stdout = mode == "bad-json" and "not json" or vim.json.encode({ ok = true, data = data }) }
	if mode == "failed" then result = { code = 1, stderr = "private stderr sentinel" } end
	if mode == "timeout" then result = { code = 124, stderr = "" } end
	if mode == "hold" then held = callback else vim.schedule(function() callback(result) end) end
	return { close = function(_, closed) if closed then closed() end end }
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
	run("Realm root")
	check_browser(root)
	run("Realm province tools/editor")
	assert(level == vim.log.levels.INFO and errors[#errors]:find("Browsing province tools/editor", 1, true))
	check_browser(child)
	run("Realm province")
	check_browser(child)
	vim.cmd("tab split")
	vim.cmd.edit({ args = { child .. "/README.md" }, magic = { file = false } })
	local preload = package.preload["mini.files"]
	package.loaded["mini.files"], package.preload["mini.files"] = nil, function() error("Mini Files is not installed") end
	before = #calls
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
	assert(vim.fn.getcwd(-1, 1) == cwd and vim.api.nvim_win_get_buf(target) == original, "Root-file adoption leaves the other tab's cwd and buffer untouched")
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

	local checkout = missing .. "/worktrees/main"
	files.open(checkout, false)
	run("Realm province")
	check_browser(missing) -- Explorer's province, not the underlying buffer's.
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
	vim.cmd.edit({ args = { root .. "/MAP.md" }, magic = { file = false } })
	original = vim.api.nvim_get_current_buf()
	vim.fn.delete(missing .. "/MAP.md")
	run("Realm province no-readme")
	check_browser(missing)
	assert(vim.fn.filereadable(missing .. "/README.md") == 0, "Browsing needs no README or MAP")
	run("Realm province unknown")
	assert(errors[#errors]:find("Unknown province", 1, true))
	local source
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
	vim.cmd.colder()
	assert(vim.fn.getqflist({ id = 0 }).id == oldlist.id and vim.deep_equal(vim.fn.getqflist(), oldlist.items), "Previous quickfix list is retained")
	vim.cmd.cclose()
	vim.api.nvim_set_current_win(target)
	assert(vim.fn.getloclist(0, { id = 0 }).id == locid and vim.fn.getcwd() == cwd)
	assert(vim.fn.filereadable(missing .. "/README.md") == 0 and vim.fn.bufnr(missing .. "/README.md") == -1, "No missing README is created or opened")
	-- Exercise real filtering/Enter and mark/Alt-Enter, not just source callbacks.
	local preview_lines, drive, finished
	pick.start = function(opts)
		local preview = opts.source.preview
		opts.source.preview = function(buf, item)
			preview(buf, item)
			preview_lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
		end
		vim.schedule(drive)
		start(opts)
		finished = true
	end
	local function run_picker(query, keys)
		finished = false
		drive = function()
			pick.set_picker_query(vim.split(query, ""))
			vim.defer_fn(function()
				vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "t", false)
			end, 50)
		end
		vim.cmd("Realm provinces")
		assert(vim.wait(2000, function() return finished end), "Picker did not finish: " .. tostring(errors[#errors]))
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
	assert(vim.wait(1000, function() return vim.fn.getqflist({ winid = 0 }).winid ~= 0 end))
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
	-- The old task must neither open UI nor overwrite a newer successful refresh.
	mode = "hold"
	vim.cmd("Realm root")
	assert(held and files.get_explorer_state() == nil, "Command returned while CLI was pending")
	mode = "ok"
	run("Realm province tools/editor")
	before = #errors
	held({ code = 1, stderr = "obsolete failure" })
	vim.wait(30, function() return false end)
	assert(#errors == before, "Superseded failure is silent")
	check_browser(child)
	assert(realm.path() == "sample › MAP.md", "Superseded failures do not clear current scope")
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
	held({ code = 124 })
	vim.wait(30, function() return false end)
	assert(#errors == before and not files.get_explorer_state(), "Discard late result from a deselected realm")
	vim.env.MONARCH_REALM_ROOT = root
	for _, broken in ipairs({ "missing-cli", "failed", "timeout", "bad-json", "bad-path", "bad-kind" }) do
		mode = broken
		before = #errors
		run("Realm root")
		assert(#errors == before + 1 and level == vim.log.levels.ERROR, "Visible failure: " .. broken)
		if broken == "missing-cli" then assert(errors[#errors]:find("Could not start monarch context realm", 1, true), errors[#errors]) end
		if broken == "timeout" then assert(errors[#errors]:find("monarch context realm timed out after 3s", 1, true), errors[#errors]) end
		if broken == "failed" then assert(errors[#errors]:find("private stderr sentinel", 1, true)) end
		assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "), "Failed realm clears stale scope")
	end
	mode = "ok"
	vim.cmd("tab split")
	files.open(checkout, false)
	before = #errors
	press("\\c")
	assert(vim.wait(1000, function() return #errors == before + 2 end) and vim.fn.getcwd() == cwd, "Cold cache never applies a delayed cwd change")
	press("\\c")
	press("q")
	assert(vim.fn.getcwd() == checkout and errors[#errors] == "Realm: Tab working directory: " .. checkout)
	vim.cmd.tabclose()
	local log = table.concat(vim.fn.readfile(vim.fn.stdpath("log") .. "/nv-realm.log"), "\n")
	assert(log:find("[ERROR] monarch context realm timed out", 1, true) and log:find("[WARN] Missing", 1, true), log)
	assert(not log:find(tmp, 1, true) and not log:find("private stderr sentinel", 1, true) and not log:find("tools/editor", 1, true), "Keep context out of persistent logs")
	vim.env.MONARCH_REALM_ROOT = nil
	assert(realm.path() == vim.fn.expand("%:~:."):gsub("/", " › "))
end, debug.traceback)
vim.system, vim.notify, pick.start, vim.fn.filereadable = system, notify, start, filereadable
vim.env.MONARCH_REALM_ROOT = env
vim.fn.delete(tmp, "rf")
assert(ok, err)
print("Realm behavior checks passed")
