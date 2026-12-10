local M = {}
local state, selected, pending, log
local labels = {}
local levels = vim.log.levels

local function fail(reason, detail)
	error({ reason = reason, detail = detail }, 0)
end

local function report(err, level)
	level = level or levels.ERROR
	local known = type(err) == "table" and type(err.reason) == "string"
	local reason = known and err.reason or "Unexpected realm error"
	local detail = known and err.detail or nil
	if not known then detail = tostring(err) end
	vim.notify("Realm: " .. reason .. (detail and ": " .. detail or ""), level)
	-- Only fixed diagnostics/exit codes go to disk, not paths, stderr or source locations.
	log = log or vim.log.new({ name = "nv-realm", format_func = function(_, severity, msg)
		return ("%s [%s] %s\n"):format(os.date("!%Y-%m-%dT%H:%M:%SZ"), severity == levels.WARN and "WARN" or "ERROR", msg)
	end })
	if level == levels.WARN then log.warn(reason) else log.error(reason) end
end

local function info(message)
	vim.notify("Realm: " .. message, levels.INFO)
end

local function within(path, root)
	return path == root or vim.startswith(path, root == "/" and root or root .. "/")
end

local function read_json(args, root)
	if root ~= vim.env.MONARCH_REALM_ROOT then fail("Realm selection changed") end
	local argv = { "monarch", unpack(args) }
	local op = table.concat(argv, " ")
	local ok, result = vim.async.pawait(3, vim.system, argv, { text = true, timeout = 3000, env = { MONARCH_REALM_ROOT = root } })
	vim.async.await(vim.schedule) -- Process callbacks can resume in a fast event.
	if not ok then fail("Could not start " .. op, tostring(result)) end
	if result.code == 124 then fail(op .. " timed out after 3s") end
	if result.code ~= 0 then
		local stderr = vim.trim(result.stderr or "")
		fail(op .. " failed (exit " .. result.code .. ")", stderr ~= "" and stderr or nil)
	end
	local decoded, value = pcall(vim.json.decode, result.stdout)
	if not decoded or type(value) ~= "table" or value.ok ~= true or type(value.data) ~= "table" then
		fail("Invalid Monarch JSON response from " .. op)
	end
	return value.data
end

local function resolved(path)
	local ok, name = pcall(vim.fn.resolve, path)
	return ok and name or nil
end

local function buffer_path(buf)
	if vim.bo[buf].buftype ~= "" then return end
	local name = vim.api.nvim_buf_get_name(buf)
	if name ~= "" then return resolved(name) end
end

local function province_for(path)
	local best
	for _, province in ipairs(state.provinces) do
		if within(path, province.root) and (not best or #province.root > #best.root) then best = province end
	end
	return best
end

local function update_buffer(buf)
	labels[buf] = nil
	if not state then return end
	local path = buffer_path(buf)
	if not path or not within(path, state.root) then return end
	local province = province_for(path)
	local scope, base = state.id, state.root
	if province then scope, base = scope .. " › " .. province.address, province.root end
	labels[buf] = scope .. " › " .. path:sub(#base + (base == "/" and 1 or 2)):gsub("/", " › ")
end

local function load_context(root)
	local realm = read_json({ "context", "realm" }, root).realm
	if type(realm) ~= "table" or type(realm.root) ~= "string" or realm.root:sub(1, 1) ~= "/"
		or type(realm.id) ~= "string" or realm.id == "" then fail("Invalid Monarch realm context") end
	local base = vim.uv.fs_realpath(realm.root)
	if not base or base ~= vim.uv.fs_realpath(root) then fail("Monarch returned a different or unavailable realm root") end
	local data = read_json({ "province", "list" }, root)
	if type(data.provinces) ~= "table" or not vim.islist(data.provinces) then fail("Invalid Monarch province list") end
	for _, province in ipairs(data.provinces) do
		local address = type(province) == "table" and province.address
		if type(address) ~= "string" or not address:match("^[%w_%-/]+$")
			or address:find("//", 1, true) or address:sub(1, 1) == "/" or address:sub(-1) == "/"
			or province.path ~= "provinces/" .. address then fail("Invalid Monarch province address/path") end
		if type(province.kind) ~= "string" or province.kind == "" then fail("Invalid Monarch province kind") end
		province.root = resolved(vim.fs.joinpath(base, province.path))
		if not province.root or not within(province.root, base) then fail("Province is outside the selected realm", address) end
	end
	return { root = base, id = realm.id, provinces = data.provinces }
end

local function cancel_refresh()
	if pending then pending:close(); pending = nil end
end

local function refresh(choose)
	cancel_refresh()
	local root = vim.env.MONARCH_REALM_ROOT
	if selected ~= root then selected, state, labels = root, nil, {} end
	if not root or root:sub(1, 1) ~= "/" then fail("Set MONARCH_REALM_ROOT to a local absolute realm path on the editor host") end
	local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
	local task = vim.async.run(load_context, root)
	pending = task
	task:on_complete(vim.schedule_wrap(function(err, realm)
		if pending ~= task then return end
		pending = nil
		if root ~= vim.env.MONARCH_REALM_ROOT then
			state, labels = nil, {}
			vim.cmd("redrawstatus!")
			return
		end
		if not err and realm.root ~= vim.uv.fs_realpath(root) then
			err = { reason = "Selected realm root changed during refresh" }
		end
		state, labels = err == nil and realm or nil, {}
		if state then
			for _, b in ipairs(vim.api.nvim_list_bufs()) do update_buffer(b) end
		end
		vim.cmd("redrawstatus!")
		if err then report(err); return end
		if choose and win == vim.api.nvim_get_current_win() and buf == vim.api.nvim_get_current_buf() then
			local ok, problem = pcall(choose, realm)
			if not ok then report(problem) end
		end
	end))
end

function M.path()
	-- Only cached scope data is read here; winbar redraws never run CLI or filesystem I/O.
	return (selected == vim.env.MONARCH_REALM_ROOT and vim.bo.buftype == "" and labels[vim.api.nvim_get_current_buf()])
		or vim.fn.expand("%:~:."):gsub("/", " › ")
end

local function browse(path, description)
	local real = vim.uv.fs_realpath(path)
	if not real or vim.fn.isdirectory(real) ~= 1 then fail("Directory no longer exists", path) end
	if not within(real, state.root) then fail("Directory is outside the selected realm", path) end
	local files = require("mini.files")
	files.open(real, false)
	local explorer = files.get_explorer_state()
	if explorer and explorer.anchor == real then info("Browsing " .. description) end
end

local function provinces_picker(realm)
	local pick = require("mini.pick")
	local items = {}
	for _, province in ipairs(realm.provinces) do
		table.insert(items, { text = province.address, path = province.root, province = province })
	end
	local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
	pick.start({ source = {
		name = "Realm provinces",
		items = items,
		preview = function(b, item)
			local p = item.province
			vim.api.nvim_buf_set_lines(b, 0, -1, false, {
				"Address: " .. p.address, "Realm: " .. realm.id, "Kind: " .. p.kind, "Path: " .. p.path,
			})
		end,
		choose = function(item)
			-- Open after Pick closes so Files targets the underlying window.
			if item then vim.schedule(function()
				if realm ~= state or selected ~= vim.env.MONARCH_REALM_ROOT or win ~= vim.api.nvim_get_current_win()
					or buf ~= vim.api.nvim_get_current_buf() then return end
				local ok, err = pcall(browse, item.path, "province " .. item.text)
				if not ok then report(err) end
			end) end
		end,
		choose_marked = function(marked)
			if realm ~= state or selected ~= vim.env.MONARCH_REALM_ROOT then return end
			local readable, omitted = {}, {}
			for _, item in ipairs(marked) do
				local path = vim.fs.joinpath(item.path, "README.md")
				local stat = vim.uv.fs_stat(path)
				if stat and stat.type == "file" and vim.fn.filereadable(path) == 1 then
					table.insert(readable, { text = item.text, path = path })
				else
					table.insert(omitted, item.text)
				end
			end
			if #omitted > 0 then report({ reason = "Missing or unreadable province README.md", detail = table.concat(omitted, ", ") }, levels.WARN) end
			if #readable > 0 then return pick.default_choose_marked(readable) end
		end,
	} })
end

local function focused_dir(explorer)
	if not explorer then return end
	local dir = vim.uv.fs_realpath(explorer.branch[explorer.depth_focus])
	if not dir or vim.fn.isdirectory(dir) ~= 1 then fail("Browsed directory no longer exists") end
	return dir
end

local function tab_cwd(target)
	if selected ~= vim.env.MONARCH_REALM_ROOT or not state or state.root ~= vim.uv.fs_realpath(selected) then
		refresh(function() info("Realm metadata ready; retry :Realm tcd" .. (target and " " .. target or "")) end)
		return info("Loading realm metadata; tab directory unchanged")
	end
	cancel_refresh()
	local files = package.loaded["mini.files"]
	local explorer = vim.bo.filetype == "minifiles" and files and files.get_explorer_state()
	local win = explorer and explorer.target_window or vim.api.nvim_get_current_win()
	local dir
	if target == "root" then
		dir = state.root
	elseif explorer then
		dir = focused_dir(explorer)
		if not within(dir, state.root) then fail("Browsed directory is outside the selected realm") end
	else
		local path = buffer_path(0)
		if not path then fail("Open a file in a province of the selected realm") end
		local province = province_for(path)
		if not province then fail("Current file is not in a province of the selected realm") end
		dir = province.root
		if vim.uv.fs_realpath(vim.fs.joinpath(state.root, province.path)) ~= dir or vim.fn.isdirectory(dir) ~= 1 then
			fail("Province directory changed or no longer exists")
		end
		-- A linked worktree has a .git file; use its parent, not the shared Git directory.
		for parent in vim.fs.parents(path) do
			if not within(parent, province.root) or parent == province.root then break end
			local marker = vim.uv.fs_lstat(parent .. "/.git")
			if marker and (marker.type == "directory" or marker.type == "file") then
				if vim.uv.fs_realpath(parent) ~= parent then fail("Checkout directory changed or no longer exists") end
				dir = parent
				break
			end
		end
	end
	vim.api.nvim_win_call(win, function()
		vim.cmd.tcd({ args = { dir }, magic = { file = false } })
	end)
	info("Tab working directory: " .. dir)
end

local function command(opts)
	local args = opts.fargs
	if args[1] == "terminal" then
		if #args ~= 2 or (args[2] ~= "scratch" and args[2] ~= "companion") then
			fail("Use :Realm terminal scratch or :Realm terminal companion")
		end
		return require("nv.terminal")[args[2]]()
	end
	if args[1] == "tcd" and (#args == 1 or (#args == 2 and args[2] == "root")) then return tab_cwd(args[2]) end
	if not ((args[1] == "root" or args[1] == "provinces") and #args == 1)
		and not (args[1] == "province" and #args <= 2) then
		fail("Use :Realm root, :Realm province [ADDRESS], :Realm provinces, :Realm tcd [root], or :Realm terminal {scratch|companion}")
	end
	local location
	if args[1] == "province" and not args[2] then
		location = focused_dir(require("mini.files").get_explorer_state()) or buffer_path(0)
	end
	refresh(function(realm)
		if args[1] == "root" then return browse(realm.root, "realm " .. realm.id) end
		if args[1] == "provinces" then return provinces_picker(realm) end
		local province
		if args[2] then
			for _, p in ipairs(realm.provinces) do if p.address == args[2] then province = p; break end end
			if not province then fail("Unknown province address", args[2]) end
		else
			province = location and province_for(location)
			if not province then fail("Current location is not in a province of the selected realm") end
		end
		browse(province.root, "province " .. province.address)
	end)
end

function M.setup()
	vim.api.nvim_create_user_command("Realm", function(opts)
		local ok, err = pcall(command, opts)
		if not ok then report(err) end
	end, {
		nargs = "+",
		desc = "Browse realm directories, set the tab cwd, or open a shell",
		complete = function(lead, line)
			local candidates = { "root", "province", "provinces", "tcd", "terminal" }
			if line:match("^%s*Realm%s+province%s+") then
				if not state or selected ~= vim.env.MONARCH_REALM_ROOT then return {} end
				candidates = vim.tbl_map(function(p) return p.address end, state.provinces)
			elseif line:match("^%s*Realm%s+tcd%s+%S*$") then candidates = { "root" }
			elseif line:match("^%s*Realm%s+terminal%s+%S*$") then candidates = { "scratch", "companion" }
			elseif not line:match("^%s*Realm%s+[^%s]*$") then return {} end
			return vim.tbl_filter(function(item) return vim.startswith(item, lead) end, candidates)
		end,
	})
	local group = vim.api.nvim_create_augroup("nv.realm", { clear = true })
	vim.api.nvim_create_autocmd({ "BufEnter", "BufFilePost", "BufWritePost" }, {
		group = group,
		desc = "Cache realm breadcrumb for file buffers",
		callback = function(ev) update_buffer(ev.buf) end,
	})
	vim.api.nvim_create_autocmd("OptionSet", {
		group = group, pattern = "buftype",
		-- OptionSet supplies buf=0; the affected buffer is current during the callback.
		callback = function() update_buffer(vim.api.nvim_get_current_buf()) end,
	})
	vim.api.nvim_create_autocmd("BufWipeout", {
		group = group, desc = "Discard cached realm breadcrumb", callback = function(ev) labels[ev.buf] = nil end,
	})
	if vim.env.MONARCH_REALM_ROOT and vim.env.MONARCH_REALM_ROOT ~= "" then
		local ok, err = pcall(refresh)
		if not ok then report(err) end
	end
end

return M
