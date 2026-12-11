local M = {}

local function file_flag(arg) return arg == "-f" or arg == "--justfile" end

local function arguments(args, cwd)
  local just = vim.fn.exepath("just")
  if just == "" then return nil, "just executable not found on the editor host's PATH" end
  if not file_flag(args[1]) then return { just }, 1 end
  if not args[2] then return nil, "expected a path after " .. args[1] end
  return { just, "--justfile", vim.fs.abspath(args[2], { cwd = cwd }) }, 3
end

local function summary(base, cwd, callback)
  local argv = vim.list_extend(vim.list_slice(base, 1), { "--color", "never", "--summary" })
  return vim.system(argv, { cwd = cwd, text = true, timeout = 1500 }, callback)
end

local function diagnostic(result, cwd)
  if result.code == 124 then return "timed out reading recipes from " .. cwd end
  local err = vim.trim(result.stderr or "")
  if err == "error: no justfile found" then
    return "no justfile found from " .. cwd .. ". Use :Just -f {path} {recipe}."
  end
  return err ~= "" and err or "could not read recipes from " .. cwd
end

function M.run(args)
  local cwd, tab = require("nv.terminal").cwd(), vim.api.nvim_get_current_tabpage()
  local function warn(msg) vim.notify("Just: " .. msg, vim.log.levels.WARN) end
  local base, first = arguments(args, cwd)
  if not base then return warn(first) end
  local ok, err = pcall(summary, base, cwd, vim.schedule_wrap(function(result)
    if result.code ~= 0 then return warn(diagnostic(result, cwd)) end
    if vim.api.nvim_get_current_tabpage() ~= tab then return warn("tab changed; task not started") end
    base[#base + 1] = "--"
    require("nv.task").run(vim.list_extend(base, vim.list_slice(args, first)), cwd)
  end))
  if not ok then warn(tostring(err)) end
end

local function paths(lead, cwd)
  local prefix, name = lead:match("^(.*[/])(.*)$")
  prefix, name = prefix or "", name or lead
  local dir = vim.uv.fs_realpath(vim.fs.abspath(prefix == "" and "." or prefix, { cwd = cwd }))
  local matches = {}
  if not dir then return matches end
  for entry, kind in vim.fs.dir(dir, { plain = true }) do
    if vim.startswith(entry, name) then
      local subdir = kind == "directory" or (kind == "link" and vim.fn.isdirectory(vim.fs.joinpath(dir, entry)) == 1)
      matches[#matches + 1] = vim.fn.escape(prefix .. entry .. (subdir and "/" or ""), " \\")
    end
  end
  return matches
end

function M.complete(lead, line, pos)
  local args = vim.api.nvim_parse_cmd(line:sub(1, pos), {}).args
  if lead ~= "" then lead = table.remove(args) or "" end
  local cwd = require("nv.terminal").cwd()
  if #args == 1 and file_flag(args[1]) then return paths(lead, cwd) end
  if #args == 0 and vim.startswith(lead, "-") then
    return vim.tbl_filter(function(s) return vim.startswith(s, lead) end, { "-f", "--justfile" })
  end
  local base, first = arguments(args, cwd)
  if not base or #args >= first then return {} end
  -- Ex completion is synchronous; use the same bounded, read-only query as preflight.
  local ok, result = pcall(function() return summary(base, cwd):wait() end)
  if not ok or result.code ~= 0 then return {} end
  return vim.tbl_filter(function(s) return vim.startswith(s, lead) end, vim.split(result.stdout, "%s+", { trimempty = true }))
end

return M
