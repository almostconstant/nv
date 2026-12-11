local valid = require("nv.rex")._valid
local fail = require("nv.rex.cli").fail
local M, bindings = {}, {}

local function named(name)
	return type(name) == "string" and name:find("%S")
end

function M.set(name, r, block)
	if not named(name) or not valid(r, block, "block") then return fail("set", "invalid_argument") end
	bindings[name] = { server = r, block = block }
	return M.get(name)
end

function M.get(name)
	if not named(name) then return fail("get", "invalid_argument") end
	local pair = bindings[name]
	if not pair then return fail("get", "not_found") end
	return { server = pair.server, block = pair.block }
end

function M.list()
	local names = vim.tbl_keys(bindings)
	table.sort(names)
	return names
end

function M.delete(name)
	if not named(name) then return fail("delete", "invalid_argument") end
	if not bindings[name] then return fail("delete", "not_found") end
	bindings[name] = nil
	return true
end

return M
