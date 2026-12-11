local M = {}

function M.current_pane()
  local pane = vim.env.REX_BLOCK
  return pane and pane:match("^block:[%w%-]+$") or nil
end

function M.task_argv(source, cwd)
  return { "rex", "--autostart=false", "split", "-s", source, "-b", source, "--cwd", cwd,
    "--focus=false", "--keep-open", "--shell=none", "--env", "PATH", "--" }
end

return M
