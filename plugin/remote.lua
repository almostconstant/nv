-- Attach to a VM-owned editor. Only the UI moves; the SSH master must outlive this nv.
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

local function connect(name, p, report)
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
  local inspect = "On " .. p.host .. ": journalctl --user -u " .. p.service .. " -n 40 --no-pager"
  local function ssh(stage, args, timeout, hint)
    local argv = { "ssh", "-nT", "-S", base .. ".ctl", "-o", "BatchMode=yes", "-o", "RemoteCommand=none", "-o", "ConnectTimeout=10" }
    local r = vim.system(vim.list_extend(argv, args), { text = true, timeout = timeout }):wait()
    if r.code ~= 0 then
      local why = r.code == 124 and "timed out" or ("exit " .. r.code)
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
  local pid, last_error
  local ready, reason = vim.wait(10000, function()
    local ok, chan = pcall(vim.fn.sockconnect, "pipe", sock, { rpc = true, trust = false })
    if ok and chan ~= 0 then
      local replied, value = pcall(vim.rpcrequest, chan, { timeout = 1000 }, "nvim_eval", "getpid()")
      pcall(vim.fn.chanclose, chan)
      if replied and type(value) == "number" and value > 0 then pid = value; return true end
      last_error = tostring(value)
    else
      last_error = ok and "could not open forwarded socket" or tostring(chan)
    end
  end, 200)
  if not ready then
    if reason == -2 then error("RPC readiness check interrupted", 0) end
    error("Editor not reachable through " .. p.host .. ":" .. p.socket .. ": " .. (last_error or "no RPC reply before timeout")
      .. ". Check the socket path and SSH AllowStreamLocalForwarding. " .. inspect, 0)
  end
  report("Editor answered (remote PID " .. pid .. "); requesting native :connect " .. sock)
  local ok, attach_error = pcall(vim.cmd.connect, { args = { sock }, magic = { file = false } })
  if not ok then error("Native :connect refused: " .. tostring(attach_error), 0) end
end

local log
local function remote(opts)
  log = log or vim.log.new({ name = "nv-remote", level = vim.log.levels.INFO })
  local function failure(name, err)
    local msg = ("Remote [%s]: %s"):format(name, err)
    log.error(msg)
    vim.notify(msg .. "\nClient log: :RemoteLog", vim.log.levels.ERROR)
  end
  local ok, list = pcall(presets)
  if not ok then return failure(opts.args ~= "" and opts.args or "presets", list) end
  local function choose(name)
    if not name then return end
    local progress = { kind = "progress", source = "nv-remote", title = "Remote: " .. name, status = "running" }
    local started, problem = pcall(connect, name, list[name], function(msg)
      log.info(name, msg)
      progress.id = vim.api.nvim_echo({ { msg } }, false, progress)
      vim.cmd.redraw()
    end)
    if progress.id then
      progress.status = started and "success" or "failed"
      vim.api.nvim_echo({ { started and "Attach requested" or "Connection failed" } }, false, progress)
    end
    if not started then failure(name, problem) end
  end
  if opts.args ~= "" then choose(opts.args)
  else vim.ui.select(vim.fn.sort(vim.tbl_keys(list)), { prompt = "Remote editor:" }, choose) end
end

vim.api.nvim_create_user_command("Remote", remote, { nargs = "?", desc = "Start or resume a named remote editor", complete = function(lead)
  local ok, list = pcall(presets)
  return ok and vim.tbl_filter(function(k) return vim.startswith(k, lead) end, vim.fn.sort(vim.tbl_keys(list))) or {}
end })
vim.api.nvim_create_user_command("RemoteLog", function()
  local path = vim.fs.joinpath(vim.fn.stdpath("log"), "nv-remote.log")
  if vim.fn.filereadable(path) ~= 1 then return vim.notify("No client connection log yet: " .. path) end
  vim.cmd.view({ args = { path }, magic = { file = false } })
  vim.cmd.normal({ args = { "G" }, bang = true })
end, { desc = "Read this client's remote connection log" })
