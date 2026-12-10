assert(vim.fn.maparg("<Space>ts", "n"):lower() == "<cmd>realm terminal scratch<cr>")
assert(vim.fn.maparg("<Space>tt", "n"):lower() == "<cmd>realm terminal companion<cr>")
assert(vim.deep_equal(vim.fn.getcompletion("Realm terminal c", "cmdline"), { "companion" }))
local function scratch() vim.cmd("Realm terminal scratch") end
local function companion() vim.cmd("Realm terminal companion") end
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
vim.cmd("Realm terminal reset")
assert(#panes == 5 and notices[#notices]:find("Use :Realm terminal scratch", 1, true))
vim.cmd.tabclose()
vim.system, vim.notify, vim.env.REX_BLOCK = old_system, old_notify, old_block
vim.fn.delete(dir, "d")
print("Terminal shell checks passed")
