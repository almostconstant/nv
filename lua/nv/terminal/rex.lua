local M = { name = "rex" }

local function block_id(value)
  return type(value) == "string" and value:match("^block:[%w%-]+$") or nil
end

function M.current_pane() return block_id(vim.env.REX_BLOCK) end

local function rex(...)
  local argv = { "rex", "--autostart=false", ... }
  local ok, result = vim.async.pawait(3, vim.system, argv, { text = true, timeout = 10000 })
  vim.async.await(vim.schedule)
  if not ok then error("Could not run rex: " .. tostring(result), 0) end
  if result.code ~= 0 then
    local detail = vim.trim(result.stderr or ""):match("^[^\n]+")
    error(("rex %s failed (exit %d)%s"):format(argv[3], result.code, detail and ": " .. detail or ""), 0)
  end
  return result.stdout
end

function M.split(source, cwd)
  local ok, reply = pcall(vim.json.decode, rex("split", "-s", source, "-b", source, "--cwd", cwd, "--json"))
  local pane = ok and type(reply) == "table" and type(reply.block_ids) == "table" and block_id(reply.block_ids[1])
  if not pane or pane == source then error("Rex did not return a new pane ID; check the session before retrying", 0) end
  return pane
end

function M.task_argv(source, cwd)
  return { "rex", "--autostart=false", "split", "-s", source, "-b", source, "--cwd", cwd,
    "--focus=false", "--keep-open", "--shell=none", "--env", "PATH", "--" }
end

function M.exists(source, pane)
  local ids = rex("block", "ls", "-s", source, "--quiet", "--short=false")
  return vim.list_contains(vim.split(ids, "\n", { plain = true }), pane)
end

function M.focus(source, pane) rex("focus", "-s", source, pane) end

return M
