local M = {}
local state, selected, pending, log
local generation = 0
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

local function buffer_name(buf)
	if vim.bo[buf].buftype ~= "" then return end
	local name = vim.api.nvim_buf_get_name(buf)
	if name ~= "" then return name end
end

local function buffer_path(buf)
	local name = buffer_name(buf)
	if name then return resolved(name) end
end

local function province_for(path)
	local best
	for _, province in ipairs(state.provinces) do
		if within(path, province.root) and (not best or #province.root > #best.root) then best = province end
	end
	return best
end

function M.update_buffer(buf)
	labels[buf] = nil
	if not state then return end
	local path = buffer_path(buf)
	if not path or not within(path, state.root) then return end
	local province = province_for(path)
	local scope, base = state.id, state.root
	if province then scope, base = scope .. " › " .. province.address, province.root end
	labels[buf] = scope .. " › " .. path:sub(#base + (base == "/" and 1 or 2)):gsub("/", " › ")
end

function M.forget_buffer(buf)
	labels[buf] = nil
end

local function valid_address(address)
	return type(address) == "string" and address:match("^[%w_%-/]+$")
		and not address:find("//", 1, true) and address:sub(1, 1) ~= "/" and address:sub(-1) ~= "/"
end

local function load_context(root)
	local realm = read_json({ "context", "realm" }, root).realm
	if type(realm) ~= "table" or type(realm.root) ~= "string" or realm.root:sub(1, 1) ~= "/"
		or type(realm.id) ~= "string" or realm.id == "" then fail("Invalid Monarch realm context") end
	local base = vim.uv.fs_realpath(realm.root)
	if not base or base ~= vim.uv.fs_realpath(root) or vim.fn.isdirectory(base) ~= 1 then
		fail("Monarch returned a different or unavailable realm root")
	end
	local data = read_json({ "province", "list" }, root)
	if type(data.provinces) ~= "table" or not vim.islist(data.provinces) then fail("Invalid Monarch province list") end
	for _, province in ipairs(data.provinces) do
		local address = type(province) == "table" and province.address
		if not valid_address(address) or province.path ~= "provinces/" .. address then
			fail("Invalid Monarch province address/path")
		end
		if type(province.kind) ~= "string" or province.kind == "" then fail("Invalid Monarch province kind") end
		-- Monarch registers directories at their exact address, never symlink aliases.
		province.root = vim.fs.joinpath(base, province.path)
		if vim.uv.fs_realpath(province.root) ~= province.root or vim.fn.isdirectory(province.root) ~= 1 then
			fail("Invalid registered province directory", address)
		end
	end
	return { root = base, id = realm.id, provinces = data.provinces }
end

local function cancel_refresh()
	generation = generation + 1 -- Invalidate picker choices even after their refresh has finished.
	local task = pending
	pending = nil
	if task then task:close() end
end

local function owns(task)
	if pending ~= task then return false end
	if selected == vim.env.MONARCH_REALM_ROOT then return true end
	pending, state, labels = nil, nil, {}
	vim.cmd.redrawstatus({ bang = true })
	return false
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
		if not owns(task) then return end
		if not err and realm.root ~= vim.uv.fs_realpath(root) then
			err = { reason = "Selected realm root changed during refresh" }
		end
		state, labels = err == nil and realm or nil, {}
		if state then
			for _, b in ipairs(vim.api.nvim_list_bufs()) do M.update_buffer(b) end
		end
		-- Both redraw and explorer closure can run user code and change the selection.
		vim.cmd.redrawstatus({ bang = true })
		if not owns(task) then return end
		if err then
			report(err)
		elseif choose and win == vim.api.nvim_get_current_win() and buf == vim.api.nvim_get_current_buf() then
			local ok, problem = pcall(choose, realm, task)
			if not owns(task) then return end
			if not ok then report(problem) end
		end
		if pending == task then pending = nil end
	end))
end

function M.path()
	-- Only cached scope data is read here; winbar redraws never run CLI or filesystem I/O.
	return (selected == vim.env.MONARCH_REALM_ROOT and vim.bo.buftype == "" and labels[vim.api.nvim_get_current_buf()])
		or vim.fn.expand("%:~:."):gsub("/", " › ")
end

local function mini(module, action)
	local ok, feature = pcall(require, module)
	if not ok then fail("Install and configure " .. module .. " to " .. action) end
	return feature
end

local function current(owner, realm)
	return owner == generation and realm == state and selected == vim.env.MONARCH_REALM_ROOT
end

local function browse(path, description)
	local owner, realm = generation, state
	local real = vim.uv.fs_realpath(path)
	if not real or vim.fn.isdirectory(real) ~= 1 then fail("Directory no longer exists", path) end
	if not within(real, realm.root) then fail("Directory is outside the selected realm", path) end
	local files = mini("mini.files", "browse directories")
	if not current(owner, realm) then return end
	files.open(real, false)
	local explorer = files.get_explorer_state()
	if current(owner, realm) and explorer and explorer.anchor == real then info("Browsing " .. description) end
end

local function provinces_picker(realm)
	local owner = generation
	local pick = mini("mini.pick", "pick provinces")
	if not current(owner, realm) then return end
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
				if not current(owner, realm) or win ~= vim.api.nvim_get_current_win()
					or buf ~= vim.api.nvim_get_current_buf() then return end
				local ok, err = pcall(browse, item.path, "province " .. item.text)
				if not ok and current(owner, realm) then report(err) end
			end) end
		end,
		choose_marked = function(marked)
			if not current(owner, realm) then return end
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
			if #readable > 0 and current(owner, realm) then return pick.default_choose_marked(readable) end
		end,
	} })
end

local function focused_explorer()
	local files = package.loaded["mini.files"]
	if vim.bo.filetype == "minifiles" and files then return files.get_explorer_state() end
end

local function focused_dir(explorer)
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
	local explorer = focused_explorer()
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
		if not province then
			local stat = vim.fs.dirname(path) == state.root and vim.uv.fs_stat(path)
			if not stat or stat.type ~= "file" then fail("Current file is not in a province of the selected realm") end
			dir = state.root
		else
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
	end
	vim.api.nvim_win_call(win, function()
		vim.cmd.tcd({ args = { dir }, magic = { file = false } })
	end)
	info("Tab working directory: " .. dir)
end

-- Explicit destinations still need a stable source, not a resolvable one.
local function source(infer, use_cwd)
	local explorer = focused_explorer()
	if explorer then
		local target = explorer.target_window
		if not target or not vim.api.nvim_win_is_valid(target) then fail("Explorer target window is unavailable") end
		local buf = vim.api.nvim_win_get_buf(target)
		return {
			path = infer and focused_dir(explorer) or nil, focus = explorer.branch[explorer.depth_focus],
			target = target, buf = buf, name = buffer_name(buf),
		}
	end
	local name = buffer_name(0)
	if not infer then return { name = name } end
	if name then
		local path = resolved(name)
		if not path or path == "" then fail("Cannot resolve current file", name) end
		return { path = path, name = name }
	end
	if not use_cwd then return {} end
	local cwd = vim.uv.fs_realpath(vim.fn.getcwd())
	if not cwd then fail("Cannot resolve working directory") end
	return { path = cwd }
end

local function landing_file(realm, province, name)
	if type(name) ~= "string" or name == "" or name:sub(1, 1) == "/" or name:find("\0", 1, true)
		or ("/" .. name .. "/"):find("/../", 1, true) then
		fail("Set g:realm_landing_file to a relative file path without .. components")
	end
	local root = province and province.root or realm.root
	if vim.uv.fs_realpath(selected) ~= realm.root
		or (province and vim.uv.fs_realpath(vim.fs.joinpath(realm.root, province.path)) ~= root) then
		fail("Registered directory changed or no longer exists")
	end
	local path = vim.fs.joinpath(root, name)
	local real = vim.uv.fs_realpath(path)
	local stat = real and within(real, root) and vim.uv.fs_stat(real)
	if not stat or stat.type ~= "file" or vim.fn.filereadable(real) ~= 1 then
		fail("Expected a readable landing file inside the registered directory", path)
	end
	return real
end

local function open_map(realm, province, origin, mods, task)
	local name = vim.g.realm_landing_file
	if name == nil then name = "MAP.md" end
	local path = landing_file(realm, province, name)
	if origin.target then
		-- Normal close may prompt, run autocmds, or be declined. Never synchronize.
		if not package.loaded["mini.files"].close() then return end
		if not owns(task) or vim.api.nvim_get_current_win() ~= origin.target
			or vim.api.nvim_get_current_buf() ~= origin.buf or buffer_name(0) ~= origin.name then return end
		if landing_file(realm, province, name) ~= path then return end
	end
	local split = mods.vertical or mods.horizontal or mods.tab >= 0
	local ok, err = pcall(vim.cmd[split and "split" or "edit"], { args = { path }, mods = mods, magic = { file = false } })
	if not ok then fail("Could not open landing file", err) end
end

local actions = { "root", "province", "provinces", "tcd" }

local function command(opts)
	local args = opts.fargs
	local first = args[1]
	if first == "tcd" and (#args == 1 or (#args == 2 and args[2] == "root")) then return tab_cwd(args[2]) end
	if first == "root" and #args == 1 then return refresh(function(realm) browse(realm.root, "realm " .. realm.id) end) end
	if first == "provinces" and #args == 1 then return refresh(provinces_picker) end
	local browsing = first == "province"
	local address
	if browsing then
		address = args[2]
	elseif first and first ~= "/" then
		address = first:gsub("^/", "")
	end
	if #args > (browsing and 2 or 1) or first == "tcd" or (address and not valid_address(address)) then
		fail("Use :Realm [ / | ADDRESS | /ADDRESS | root | province [ADDRESS] | provinces | tcd [root] ]")
	end
	local infer = not address and first ~= "/"
	local origin = source(infer, not browsing)
	refresh(function(realm, task)
		local ok, context = pcall(source, infer, not browsing)
		if not ok or not vim.deep_equal(origin, context) or not owns(task) then return end
		local province
		if address then
			for _, p in ipairs(realm.provinces) do if p.address == address then province = p; break end end
			if not province then fail("Unknown province address", address) end
		elseif origin.path then
			province = province_for(origin.path)
		end
		if not browsing then return open_map(realm, province, origin, opts.smods, task) end
		if not province then fail("Current location is not in a province of the selected realm") end
		browse(province.root, "province " .. province.address)
	end)
end

function M.command(opts)
	local ok, err = pcall(command, opts)
	if not ok then report(err) end
end

function M.complete(lead, line, cursor)
	local args = line:sub(1, cursor):match("%f[%w]Realm%s+(.*)$")
	if not args then return {} end
	local first = not args:find("%s")
	local candidates = {}
	if first then
		vim.list_extend(candidates, actions)
		table.insert(candidates, "/")
	elseif args:match("^tcd%s+%S*$") then
		return vim.startswith("root", lead) and { "root" } or {}
	elseif not args:match("^province%s+%S*$") then
		return {}
	end
	if state and selected == vim.env.MONARCH_REALM_ROOT then
		for _, p in ipairs(state.provinces) do
			local slash = first and (vim.startswith(lead, "/") or vim.list_contains(actions, p.address))
			table.insert(candidates, slash and "/" .. p.address or p.address)
		end
	end
	return vim.tbl_filter(function(item) return vim.startswith(item, lead) end, candidates)
end

function M.startup()
	if vim.env.MONARCH_REALM_ROOT and vim.env.MONARCH_REALM_ROOT ~= "" then
		local ok, err = pcall(refresh)
		if not ok then report(err) end
	end
end

return M
