-- Attach to a VM-owned editor. Only the UI moves; the SSH master must outlive this nv.
local async = vim.async
local pending, log

local function config_path()
  return vim.fs.joinpath(vim.env.XDG_CONFIG_HOME or (vim.env.HOME .. "/.config"), "nv-remotes.json")
end

local function presets()
  local path = config_path()
  if vim.fn.filereadable(path) ~= 1 then error("No readable preset file: " .. path .. " (see docs/remote.md)", 0) end
  local ok, list = pcall(vim.json.decode, table.concat(vim.fn.readfile(path), "\n"))
  if not ok then error("Invalid JSON in " .. path .. ": " .. list, 0) end
  if type(list) ~= "table" or vim.islist(list) or not next(list) then
    error("Expected a non-empty JSON object of named presets in " .. path, 0)
  end
  return list
end

local function matches(value, pattern)
  return type(value) == "string" and value:match(pattern) ~= nil
end

local function validate(name, p)
  if not p then error("Unknown preset; check " .. config_path(), 0) end
  if type(p) ~= "table" or not matches(p.host, "^[%w_][%w._@-]*$") then error("Expected host: an SSH host or alias", 0) end
  if not matches(p.service, "^[%w_][%w._@-]*%.service$") then error("Expected service: a systemd user unit ending in .service", 0) end
  if not matches(p.socket, "^/[^:%c]+$") then error("Expected socket: an absolute VM Unix socket path without ':' or control characters", 0) end
  if vim.fn.executable("ssh") ~= 1 then error("OpenSSH client (ssh) not found on PATH", 0) end

  -- A short path fits macOS sun_path even with long $HOME / $TMPDIR values.
  local uid = vim.uv.getuid()
  local dir = "/tmp/nv-remote-" .. uid
  local made, err, code = vim.uv.fs_mkdir(dir, 448)
  if not made and code ~= "EEXIST" then error("Cannot create " .. dir .. ": " .. tostring(err), 0) end
  local st = vim.uv.fs_lstat(dir)
  if not st or st.type ~= "directory" or st.uid ~= uid or st.mode % 512 ~= 448 then
    error("Refusing unsafe socket directory " .. dir .. "; expected an owned mode-0700 directory, not a symlink", 0)
  end
  local base = dir .. "/" .. vim.fn.sha256(vim.json.encode({ name, p.host, p.service, p.socket })):sub(1, 24)
  local sock = base .. ".sock"
  local existing = vim.uv.fs_lstat(sock)
  if existing and existing.type ~= "socket" then error("Refusing to replace non-socket " .. sock, 0) end
  return base, sock
end

local function sole_ui()
  local uis = vim.api.nvim_list_uis()
  return #uis == 1 and uis[1].chan or nil
end

local ui_changed = "The initiating UI is no longer the sole attached UI. Retry :Remote from the intended client with exactly one UI attached"

local function active(attempt)
  return pending == attempt and not attempt.cancelled
end

local function connect(attempt, p, base, sock, report)
  local inspect = "On " .. p.host .. ": journalctl --user -u " .. p.service .. " -n 40 --no-pager"
  local function ssh(stage, args, timeout, hint)
    if sole_ui() ~= attempt.ui_chan then error(ui_changed, 0) end
    local argv = { "ssh", "-nT", "-S", base .. ".ctl", "-o", "BatchMode=yes", "-o", "RemoteCommand=none", "-o", "ConnectTimeout=10" }
    -- SystemObj is closable: closing the task stops only this local SSH child.
    local ok, r = async.pawait(3, vim.system, vim.list_extend(argv, args), { text = true, timeout = timeout })
    async.await(vim.schedule) -- vim.system can resume us in a fast event.
    if not ok then error(("%s (could not run ssh): %s. %s"):format(stage, tostring(r), hint), 0) end
    if r.code ~= 0 or r.signal ~= 0 then
      local why = r.code == 124 and "timed out" or (r.signal ~= 0 and "signal " .. r.signal or "exit " .. r.code)
      local detail = vim.trim(r.stderr or ""):gsub("[%c]+", " "):sub(1, 2000)
      error(("%s (%s)%s. %s"):format(stage, why, detail == "" and "" or ": " .. detail, hint), 0)
    end
  end
  report("Ensuring " .. p.service .. " is running on " .. p.host .. " (SSH, up to 110s)")
  ssh("SSH / systemctl --user start " .. p.service, { "-o", "ControlMaster=auto", "-o", "ControlPersist=10m",
    "-o", "ClearAllForwardings=yes", "-o", "ForwardAgent=no", "-o", "StreamLocalBindUnlink=yes", "-o", "ServerAliveInterval=15",
    "--", p.host, "sh", "-c",
    [['export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"; exec systemctl --user start "$1"']],
    "sh", p.service }, 110000,
    "Check non-interactive SSH authentication and host-key trust. " .. inspect)
  report("Service started or already active; opening or reusing " .. sock .. " → " .. p.host .. ":" .. p.socket)
  -- This is a local mux request: don't add unrelated forwards from the user's SSH config.
  ssh("SSH socket forwarding", { "-F", "/dev/null", "-O", "forward", "-L", sock .. ":" .. p.socket, "--", p.host }, 10000,
    "Check the SSH control connection and Unix-socket forwarding permissions")

  report("Waiting for the editor to answer RPC (up to 10s)")
  local deadline = vim.uv.hrtime() + 10000 * 1e6
  local function remaining()
    return math.floor((deadline - vim.uv.hrtime()) / 1e6)
  end
  local pid, last_error
  while active(attempt) and remaining() > 0 do
    local ok, chan = pcall(vim.fn.sockconnect, "pipe", sock, { rpc = true, trust = false })
    if ok and chan ~= 0 then
      local timeout = math.min(1000, remaining())
      local replied, value
      -- Each request is synchronous; only the gap between probes is async.
      if timeout > 0 and active(attempt) then
        replied, value = pcall(vim.rpcrequest, chan, { timeout = timeout }, "nvim_eval", "getpid()")
      end
      pcall(vim.fn.chanclose, chan)
      if replied and type(value) == "number" and value > 0 then
        if vim.uv.hrtime() <= deadline then pid = value else last_error = "RPC reply arrived after the deadline" end
        break
      end
      if replied ~= nil then last_error = replied and "invalid editor PID" or tostring(value) end
    else
      last_error = ok and "could not open forwarded socket" or tostring(chan)
    end
    local left = remaining()
    if not active(attempt) or left <= 0 then break end
    async.sleep(math.min(200, left)) -- sleep resumes on the main loop
  end
  if not active(attempt) then return end
  if not pid then
    error("Editor not reachable through " .. p.host .. ":" .. p.socket .. ": " .. (last_error or "no RPC reply before timeout")
      .. ". Check the socket path and SSH AllowStreamLocalForwarding. " .. inspect, 0)
  end
  report("Editor answered (remote PID " .. pid .. "); requesting native :connect " .. sock)
  -- Progress callbacks can cancel or change the UIs. Native :connect uses the current UI.
  if not active(attempt) then return end
  if sole_ui() ~= attempt.ui_chan then error(ui_changed, 0) end
  attempt.handoff = true
  local ok, attach_error = pcall(vim.cmd.connect, { args = { sock }, magic = { file = false } })
  if not ok then error("Native :connect refused: " .. tostring(attach_error), 0) end
  -- A declined native confirmation can return without throwing. Check the original channel only.
  for _, ui in ipairs(vim.api.nvim_list_uis()) do
    if ui.chan == attempt.ui_chan then
      error("Native :connect refused: the initiating UI did not detach. Check local changes and retry", 0)
    end
  end
end

local function failure(name, err)
  local msg = ("Remote [%s]: %s"):format(name, err)
  log.error(msg)
  vim.notify(msg .. "\nClient log: :RemoteLog", vim.log.levels.ERROR)
end

local function busy()
  if not pending then return false end
  vim.notify(("Remote [%s]: %s"):format(pending.name, pending.cancelled
    and "Cancellation cleanup in progress; wait before retrying :Remote"
    or "Setup already pending; wait or use :RemoteCancel before retrying"), vim.log.levels.WARN)
  return true
end

local function remote(opts)
  if busy() then return end
  log = log or vim.log.new({ name = "nv-remote", level = vim.log.levels.INFO })
  local label = opts.args ~= "" and opts.args or "presets"
  local ui_chan = sole_ui()
  if not ui_chan then
    return failure(label, ":Remote requires exactly one attached UI. Start nv with a UI or disconnect extra UIs before retrying")
  end
  local ok, list = pcall(presets)
  if not ok then return failure(label, list) end
  local function choose(name)
    if not name or busy() then return end
    if sole_ui() ~= ui_chan then return failure(name, ui_changed) end
    local valid, base, sock = pcall(validate, name, list[name])
    if not valid then return failure(name, base) end
    -- Like native SSH progress, truncate in the command area to avoid hit-enter prompts.
    local progress = { kind = "progress", source = "nv-remote", title = "Remote: " .. name, status = "running", _truncate = true }
    local attempt = { name = name, ui_chan = ui_chan }
    pending = attempt
    attempt.task = async.run(function()
      async.await(vim.schedule) -- Let the initiating command or picker finish first.
      connect(attempt, list[name], base, sock, function(msg)
        log.info(name, msg)
        progress.id = vim.api.nvim_echo({ { msg } }, false, progress)
      end)
    end)
    attempt.task:on_complete(vim.schedule_wrap(function(err)
      if pending ~= attempt then return end
      pending = nil
      if progress.id then
        progress.status = (attempt.cancelled or err) and "failed" or "success"
        local msg = attempt.cancelled and "Setup cancelled" or (err and "Connection failed" or "Attach requested")
        vim.api.nvim_echo({ { msg } }, false, progress)
      end
      if err and not attempt.cancelled then failure(name, err) end
    end))
  end
  if opts.args ~= "" then choose(opts.args)
  else vim.ui.select(vim.fn.sort(vim.tbl_keys(list)), { prompt = "Remote editor:" }, choose) end
end

vim.api.nvim_create_user_command("Remote", remote, { nargs = "?", desc = "Start or resume a named remote editor", complete = function(lead)
  local ok, list = pcall(presets)
  return ok and vim.tbl_filter(function(k) return vim.startswith(k, lead) end, vim.fn.sort(vim.tbl_keys(list))) or {}
end })
vim.api.nvim_create_user_command("RemoteCancel", function()
  local attempt = pending
  if not attempt then return vim.notify("Remote: No pending setup to cancel", vim.log.levels.INFO) end
  if attempt.cancelled then busy(); return end
  if attempt.handoff then
    return vim.notify("Remote: Native :connect already started; no pending setup to cancel", vim.log.levels.WARN)
  end
  attempt.cancelled = true -- Revoke authority before closing, even if a probe is still on the stack.
  attempt.task:close()
  -- Keep the single-flight slot until local cleanup finishes. Don't stop the VM or SSH master.
  local msg = ("Remote [%s]: Setup cancelled"):format(attempt.name)
  log.info(msg .. "; any service or forward already started is left alone")
  vim.notify(msg, vim.log.levels.INFO)
end, { desc = "Cancel pending local remote editor setup" })
vim.api.nvim_create_user_command("RemoteLog", function()
  local path = vim.fs.joinpath(vim.fn.stdpath("log"), "nv-remote.log")
  if vim.fn.filereadable(path) ~= 1 then return vim.notify("No client connection log yet: " .. path) end
  vim.cmd.view({ args = { path }, magic = { file = false } })
  vim.cmd.normal({ args = { "G" }, bang = true })
end, { desc = "Read this client's remote connection log" })
