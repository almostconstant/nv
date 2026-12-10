local M = {}
local state, selected, failure
local labels = {}

local function fail(message)
	error(message, 0)
end

local function report(message)
	vim.notify("Realm: " .. tostring(message), vim.log.levels.ERROR)
end

local function within(path, root)
	return path == root or path:sub(1, #root + 1) == root .. "/"
end

local function canonical(path)
	return vim.uv.fs_realpath(path) or vim.fs.normalize(path)
end

local function read_json(args, root)
	local command = { "monarch" }
	vim.list_extend(command, args)
	local result = vim.system(command, { text = true, env = { MONARCH_REALM_ROOT = root } }):wait(3000)
	if result.code ~= 0 then
		fail("monarch " .. table.concat(args, " ") .. " failed: " .. (result.stderr or ""))
	end
	local ok, value = pcall(vim.json.decode, result.stdout)
	if not ok or type(value) ~= "table" or value.ok ~= true or type(value.data) ~= "table" then
		fail("Invalid Monarch JSON response")
	end
	return value.data
end

local function buffer_path(buf)
	if vim.bo[buf].buftype ~= "" then return end
	local name = vim.api.nvim_buf_get_name(buf)
	if name == "" then return end
	-- Resolve existing parents too, so new files through symlinks keep their real scope.
	return vim.uv.fs_realpath(name)
		or vim.fs.joinpath(canonical(vim.fs.dirname(name)), vim.fs.basename(name))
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
	labels[buf] = scope .. " › " .. path:sub(#base + 2):gsub("/", " › ")
end

local function refresh(force)
	local root = vim.env.MONARCH_REALM_ROOT
	if not force and root == selected then
		if failure then fail(failure) end
		if not state then fail("Set MONARCH_REALM_ROOT to a local absolute realm path on the editor host") end
		return state
	end
	selected, state, failure, labels = root, nil, nil, {}
	local ok, result = pcall(function()
		if not root or root == "" or root:sub(1, 1) ~= "/" then
			fail("Set MONARCH_REALM_ROOT to a local absolute realm path on the editor host")
		end
		local context = read_json({ "context", "realm" }, root)
		local realm = context.realm
		if type(realm) ~= "table" or type(realm.root) ~= "string" or realm.root:sub(1, 1) ~= "/"
			or type(realm.id) ~= "string" or realm.id == "" then fail("Invalid Monarch realm context") end
		local data = read_json({ "province", "list" }, root)
		if type(data.provinces) ~= "table" or not vim.islist(data.provinces) then fail("Invalid Monarch province list") end
		local loaded = { root = canonical(realm.root), id = realm.id, provinces = {} }
		for _, province in ipairs(data.provinces) do
			local address = province.address
			if type(address) ~= "string" or not address:match("^[%w_%-/]+$")
				or address:find("//", 1, true) or address:sub(1, 1) == "/" or address:sub(-1) == "/"
				or province.path ~= "provinces/" .. address then fail("Invalid Monarch province address/path") end
			if type(province.kind) ~= "string" or province.kind == "" then fail("Invalid Monarch province kind") end
			local path = canonical(vim.fs.joinpath(loaded.root, province.path))
			if not within(path, loaded.root) then fail("Province is outside the selected realm: " .. address) end
			province.root = path
			table.insert(loaded.provinces, province)
		end
		return loaded
	end)
	if not ok then failure = tostring(result); fail(failure) end
	state = result
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do update_buffer(buf) end
	return state
end

function M.path()
	-- Only cached scope data is read here; winbar redraws never run CLI or filesystem I/O.
	return (selected == vim.env.MONARCH_REALM_ROOT and labels[vim.api.nvim_get_current_buf()])
		or vim.fn.expand("%:~:."):gsub("/", " › ")
end

local function browse(path)
	require("mini.files").open(path, false)
end

local function provinces_picker(realm)
	local pick = require("mini.pick")
	local items = {}
	for _, province in ipairs(realm.provinces) do
		table.insert(items, { text = province.address, path = province.root, province = province })
	end
	pick.start({ source = {
		name = "Realm provinces",
		items = items,
		preview = function(buf, item)
			local p = item.province
			vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
				"Address: " .. p.address, "Realm: " .. realm.id, "Kind: " .. p.kind, "Path: " .. p.path,
			})
		end,
		choose = function(item)
			-- Open after Pick closes so Files targets the underlying window.
			if item then vim.schedule(function() browse(item.path) end) end
		end,
		choose_marked = function(marked)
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
			if #omitted > 0 then report("Missing or unreadable province README.md: " .. table.concat(omitted, ", ")) end
			if #readable > 0 then return pick.default_choose_marked(readable) end
		end,
	} })
end

local function command(opts)
	local args = opts.fargs
	if not ((args[1] == "root" or args[1] == "provinces" or args[1] == "tcd") and #args == 1)
		and not (args[1] == "province" and #args <= 2) then
		fail("Use :Realm root, :Realm province [ADDRESS], :Realm provinces, or :Realm tcd")
	end
	local realm = refresh(true)
	if args[1] == "root" then return browse(realm.root) end
	if args[1] == "provinces" then return provinces_picker(realm) end
	if args[2] then
		for _, province in ipairs(realm.provinces) do
			if province.address == args[2] then return browse(province.root) end
		end
		fail("Unknown province address: " .. args[2])
	end

	local explorer = require("mini.files").get_explorer_state()
	local dir = explorer and vim.uv.fs_realpath(explorer.branch[explorer.depth_focus])
	if explorer and not dir then fail("Browsed directory no longer exists") end
	if args[1] == "tcd" then
		if not explorer then fail("Open Mini Files to choose a directory first") end
		if not within(dir, realm.root) then fail("Browsed directory is outside the selected realm") end
		-- Apply native :tcd in the editing window, not the disposable explorer float.
		return vim.api.nvim_win_call(explorer.target_window, function()
			vim.cmd.tcd({ args = { dir }, magic = { file = false } })
		end)
	end
	local path = dir or buffer_path(0)
	local province = path and province_for(path)
	if not province then fail("Current location is not in a province of the selected realm") end
	return browse(province.root)
end

function M.setup()
	vim.api.nvim_create_user_command("Realm", function(opts)
		local ok, err = pcall(command, opts)
		if not ok then report(err) end
	end, {
		nargs = "+",
		desc = "Browse realm directories or set the tab working directory",
		complete = function(lead, line)
			local candidates = { "root", "province", "provinces", "tcd" }
			if line:match("^%s*Realm%s+province%s+") then
				local ok, realm = pcall(refresh, false)
				if not ok then report(realm); return {} end
				candidates = vim.tbl_map(function(p) return p.address end, realm.provinces)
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
	vim.api.nvim_create_autocmd("BufWipeout", {
		group = group,
		desc = "Discard cached realm breadcrumb",
		callback = function(ev) labels[ev.buf] = nil end,
	})
	vim.schedule(function()
		if vim.env.MONARCH_REALM_ROOT and vim.env.MONARCH_REALM_ROOT ~= "" then
			local ok, err = pcall(refresh, true)
			if not ok then report(err) end
		end
	end)
end

return M
