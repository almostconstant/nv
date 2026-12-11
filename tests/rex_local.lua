local root, fn = vim.uv.cwd(), vim.fn
vim.opt.rtp:prepend(root)
vim.system = function() error("Unexpected process") end

local function source(f, path)
	local file = vim.uv.fs_realpath(debug.getinfo(f, "S").source:sub(2))
	assert(file == root .. "/lua/nv/" .. path)
	print(file)
end

local function rejects(op, kind, value, err)
	assert(value == nil and err and err.op == op and err.kind == kind and err.message, vim.inspect(err))
	assert(not vim.inspect(err):find("private"))
end

local region = require("nv.region")
source(region.motion, "region.lua")
local function state()
	return {
		fn.getcurpos(), fn.getmarklist("%"), fn.visualmode(), fn.getreginfo('"'), fn.getreginfo("0"),
		fn.getreginfo("a"), vim.o.selection, vim.o.virtualedit, vim.o.operatorfunc, vim.bo.tabstop,
		vim.b.changedtick, vim.api.nvim_buf_get_lines(0, 0, -1, false),
	}
end

local function read(op, kind)
	local before = state()
	local value, err = region[op](kind)
	assert(vim.deep_equal(before, state()), op .. " changed editor state")
	if value == nil then rejects(op, "invalid_argument", value, err) else assert(not err) end
	return value
end

fn.setreg("a", "saved")
fn.setreg('"', "keep")
assert(read("motion", "line") == nil and read("selection") == nil)
vim.api.nvim_buf_set_lines(0, 0, -1, false, { "aé日z ", "b\tc", "cdéf", "", "x\0private" })
local function normal(keys)
	vim.cmd.normal({ args = { "gg0" .. keys }, bang = true })
end

local function motion(keys, expected_kind, expected)
	local called
	_G.operator = function(kind)
		assert(kind == expected_kind)
		local actual = read("motion", kind)
		assert(actual == expected, vim.inspect(actual))
		called = true
	end
	normal(keys)
	assert(called)
end

local function visual(keys, expected)
	normal(keys .. "\027")
	local actual = read("selection")
	assert(actual == expected, vim.inspect(actual))
end

vim.o.operatorfunc = "v:lua.operator"
motion("g@3l", "char", "aé日")
motion("jg@k", "line", "aé日z \nb\tc")
motion("g@3j", "line", "aé日z \nb\tc\ncdéf\n")
motion("jjjg@_", "line", "")
motion("g@\0222j", "block", "a\nb\nc")
motion("l\022jjlg@", "block", "é \n  \ndé")
motion("g@G", "line", nil)
visual("jVk", "aé日z \nb\tc")
visual("jjjV", "")
visual("VG", nil)
visual("2lvhh", "aé日")
vim.o.selection = "exclusive"
assert(read("selection") == "aé")
visual("\022jjll", "aé\nb \ncd")
motion("g@3l", "char", "aé日")
assert(read("motion", "private") == nil and read("motion") == nil)
fn.setpos("']", { 0, 1, 100, 0 })
assert(read("motion", "char") == nil)
vim.cmd("delmarks < >")
assert(read("selection") == nil)

vim.o.selection = "inclusive"
vim.api.nvim_buf_set_lines(0, 0, -1, false, { "ab", "abcdef", "ab" })
local function endpoints() return { fn.getpos("'<"), fn.getpos("'>") } end
visual("\022jj$", "ab\nabc\nab")
local saved = endpoints()
visual("\022jjll", "ab\nabc\nab")
assert(vim.deep_equal(saved, endpoints()))
normal("\022jj$y")
assert(fn.getreg('"', 1, true)[2] == "abcdef")
assert(not package.loaded["nv.rex"] and not package.loaded["nv.rex.cli"] and not package.loaded["mini.pick"])
print("motion and saved Visual regions passed")

-- Issue real refs locally, then reject all further requests.
local responses = {
	connect = { instance_id = "fixture" },
	sessions = { sessions = { { session_id = "session:1" } } },
	blocks = { blocks = { { block_id = "block:1", creator_name = "nonterminal" } } },
}
require("nv.rex.cli").call = function(_, op) return assert(responses[op], "Unexpected Rex I/O") end
local function refs()
	local r = assert(require("nv.rex").connect())
	local session = assert(r:sessions())[1].ref
	return r, assert(r:blocks(session))[1].ref
end
local r, block = refs()
local other, foreign = refs()
responses = {}
local targets = require("nv.rex.targets")
source(targets.set, "rex/targets.lua")
local function check(pair, handle, ref)
	assert(pair.server == handle and pair.block == ref)
end
local first = assert(targets.set("private", r, block))
check(first, r, block)
local copy = assert(targets.get("private"))
assert(copy ~= first and copy ~= targets.get("private"))
copy.server, copy.block = nil, nil
check(targets.get("private"), r, block)
assert(targets.set("Private", other, foreign))
assert(targets.set(" private ", r, block))
local names = { " private ", "Private", "private" }
local listed = targets.list()
assert(vim.deep_equal(listed, names))
listed[1] = nil

for _, name in ipairs({ "", " \t\n", false, {}, 1 }) do
	rejects("set", "invalid_argument", targets.set(name, r, block))
	rejects("get", "invalid_argument", targets.get(name))
	rejects("delete", "invalid_argument", targets.delete(name))
end
rejects("set", "invalid_argument", targets.set("private", {}, block))
rejects("set", "invalid_argument", targets.set("private", r, block.session))
rejects("set", "invalid_argument", targets.set("private", r, foreign))
rejects("set", "invalid_argument", targets.set("private", r))
rejects("get", "not_found", targets.get("private?"))
rejects("delete", "not_found", targets.delete("private?"))
assert(vim.deep_equal(targets.list(), names))
check(targets.get("private"), r, block)
check(targets.get("Private"), other, foreign)

local pending = vim.async.run(function()
	local pair = assert(targets.get("private"))
	vim.async.await(vim.schedule)
	return pair
end)
assert(pending:status() == "awaiting")
check(targets.set("private", other, foreign), other, foreign)
check(pending:wait(1000), r, block)
local replacement = assert(targets.get("private"))
for _, name in ipairs(names) do assert(targets.delete(name) == true) end
check(first, r, block)
check(replacement, other, foreign)
assert(#targets.list() == 0)
rejects("get", "not_found", targets.get("private"))
print("local named targets passed")
