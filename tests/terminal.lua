assert(vim.fn.maparg("<Space>ts", "n"):lower() == "<cmd>shell scratch<cr>")
assert(vim.fn.maparg("<Space>tt", "n"):lower() == "<cmd>shell companion<cr>")
assert(vim.deep_equal(vim.fn.getcompletion("Shell c", "cmdline"), { "companion" }))
assert(vim.deep_equal(vim.fn.getcompletion("Shell s", "cmdline"), { "scratch" }))
assert(not vim.tbl_contains(vim.fn.getcompletion("Realm ", "cmdline"), "terminal"))
local function scratch() vim.cmd("Shell scratch") end
local function companion() vim.cmd("Shell companion") end
local function press(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "xt", false)
end
local source = "block:editor"
local old_system, old_notify, old_block = vim.system, vim.notify, vim.env.REX_BLOCK
local calls, notices, panes = {}, {}, {}
local fail_list = false
vim.notify = function(msg) notices[#notices + 1] = msg end
vim.system = function(argv, _, cb)
  assert(argv[1] == "rex" and argv[2] == "--autostart=false")
  local cmd = argv[3]
  local code, output = 0, ""
  if cmd == "split" then
    assert(vim.deep_equal(vim.list_slice(argv, 4, 8), { "-s", source, "-b", source, "--cwd" }))
    assert(argv[10] == "--json")
    panes[#panes + 1] = "block:shell-" .. (#calls + 1)
    output = vim.json.encode({ block_ids = { panes[#panes] } })
  elseif cmd == "block" then
    assert(vim.deep_equal(vim.list_slice(argv, 4), { "ls", "-s", source, "--quiet", "--short=false" }))
    output = table.concat(panes, "\n") .. "\n"
    if fail_list then code = 1 end
  else
    assert(cmd == "focus" and argv[4] == "-s" and argv[5] == source and vim.list_contains(panes, argv[6]))
  end
  calls[#calls + 1] = argv
  vim.schedule(function() cb({ code = code, stdout = output, stderr = "" }) end)
end
local function wait(f) assert(vim.wait(1000, f), vim.inspect({ calls = calls, notices = notices })) end
local dir = vim.fn.tempname() .. " 'shell here'"
vim.fn.mkdir(dir, "p")
vim.cmd.tabnew()
vim.cmd.lcd(vim.fn.fnameescape(dir))
vim.env.REX_BLOCK = nil
scratch()
assert(#calls == 0 and notices[1]:find("no supported terminal", 1, true))
vim.env.REX_BLOCK = source
press("<Space>ts"); scratch(); press("<Space>tt"); companion()
wait(function() return vim.t.nv_companion ~= nil end)
assert(#calls == 3 and #panes == 3)
for _, c in ipairs(calls) do assert(c[9] == dir) end
local original = vim.t.nv_companion.pane
vim.cmd.tcd("/")
vim.cmd.lcd(vim.fn.fnameescape(dir)) -- A window override must not replace the chosen tab cwd.
companion()
wait(function() return #calls == 5 end)
assert(calls[5][3] == "focus" and calls[5][6] == original)
vim.cmd.tabnew()
companion()
wait(function() return vim.t.nv_companion ~= nil end)
assert(#panes == 4 and vim.t.nv_companion.pane ~= original)
vim.cmd.tabclose()
assert(vim.t.nv_companion.pane == original)
fail_list = true
companion()
wait(function() return #notices == 2 end)
assert(#panes == 4 and vim.t.nv_companion.pane == original)
fail_list = false
panes[3] = "block:unrelated"
companion()
wait(function() return vim.t.nv_companion.pane ~= original end)
assert(calls[#calls][3] == "split" and calls[#calls][9] == "/" and #panes == 5)
for _, cmd in ipairs({ "Shell", "Shell reset", "Shell scratch extra" }) do
  local before = #calls
  vim.cmd(cmd)
  assert(#calls == before and notices[#notices] == "Use :Shell scratch or :Shell companion")
end
vim.cmd.tabclose()
vim.system, vim.notify, vim.env.REX_BLOCK = old_system, old_notify, old_block
vim.fn.delete(dir, "d")
print("Terminal shell checks passed")
