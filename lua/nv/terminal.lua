local M = {}
-- A backend identifies the editor pane and can split, check, and focus a pane on that host.
local backends = { require("nv.terminal.rex") }
local pending = {}

function M.cwd()
  return vim.fn.haslocaldir(-1, 0) == 1 and vim.fn.getcwd(-1, 0) or vim.fn.getcwd()
end

local function open(companion)
  local tab = vim.api.nvim_get_current_tabpage()
  local cwd = M.cwd()
  for _, backend in ipairs(backends) do
    local source = backend.current_pane()
    if source then
      if companion and pending[tab] then return end
      if companion then pending[tab] = true end
      vim.async.run(function()
        local saved = companion and vim.t[tab].nv_companion
        if saved and saved.backend == backend.name and saved.source == source then
          local exists = backend.exists(source, saved.pane)
          if vim.api.nvim_get_current_tabpage() ~= tab then return end
          if exists then return backend.focus(source, saved.pane) end
        end
        assert(vim.fn.isdirectory(cwd) == 1, "Working directory no longer exists")
        local pane = backend.split(source, cwd)
        if companion and vim.api.nvim_tabpage_is_valid(tab) then
          vim.t[tab].nv_companion = { backend = backend.name, source = source, pane = pane }
        end
      end):on_complete(function(err)
        if companion then pending[tab] = nil end
        if err then vim.notify("Terminal: " .. tostring(err), vim.log.levels.ERROR) end
      end)
      return
    end
  end
  vim.notify("Terminal: no supported terminal pane on the editor host", vim.log.levels.WARN)
end

function M.scratch() open(false) end
function M.companion() open(true) end

return M
