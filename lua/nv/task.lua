local M = {}

function M.run(args, cwd)
  cwd = cwd or require("nv.terminal").cwd()
  local rex = require("nv.terminal.rex")
  local source = rex.current_pane()
  local argv = source and rex.task_argv(source, cwd) or require("nv.terminal.kitty").task_argv(cwd)
  if not argv then
    return vim.notify("Task: open nv in Rex or a local Kitty pane with remote control enabled", vim.log.levels.WARN)
  end

  -- Positional arguments stay literal; even a silent task leaves a visible result.
  vim.list_extend(argv, { "/bin/sh", "-c",
    [[cd -- "$1" || exit 1; shift; (exec "$@"); rc=$?; printf '\n[exit %d]\n' "$rc"; exit "$rc"]], "nv-task", cwd })
  vim.list_extend(argv, args)
  local ok, err = pcall(vim.system, argv, { text = true, timeout = 10000 }, vim.schedule_wrap(function(result)
    if result.code ~= 0 then
      local detail = vim.trim(result.stderr or "")
      vim.notify(("Task: %s launch failed (exit %d): %s"):format(argv[1], result.code, detail), vim.log.levels.ERROR)
    end
  end))
  if not ok then vim.notify("Task: could not start " .. argv[1] .. ": " .. tostring(err), vim.log.levels.ERROR) end
end

return M
