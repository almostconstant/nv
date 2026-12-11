local M = {}

function M.task_argv(cwd)
  local id, socket = vim.env.KITTY_WINDOW_ID or "", vim.env.KITTY_LISTEN_ON or ""
  if not id:match("^[1-9]%d*$") or not socket:match("^unix:[/@].+") then return end
  return { "kitten", "@", "--to", socket, "launch", "--match", "window_id:" .. id,
    "--next-to", "id:" .. id, "--location=vsplit", "--keep-focus", "--hold",
    "--cwd", cwd, "--env", "PATH=" .. vim.env.PATH, "--" }
end

return M
