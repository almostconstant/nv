-- Reading mode coordinates existing renderers; it never rewrites the buffer.
local M = {}
local active
local reading_options = {
  wrap = true,
  linebreak = true,
  breakindent = false,
  number = false,
  relativenumber = false,
  signcolumn = "no",
  foldcolumn = "0",
  statuscolumn = "",
  list = false,
  colorcolumn = "",
  spell = false,
}

local function clear_images(state)
  for _, image in pairs(state.images) do
    image:close()
  end
  state.images = {}
end

-- Snacks has no per-buffer document-image toggle. Own placements instead of
-- attaching its persistent inline controller or patching plugin internals.
local function update_images()
  local state = active
  if not state then
    return
  end
  state.scan = state.scan + 1
  local scan = state.scan
  Snacks.image.terminal.detect(function()
    if active ~= state or state.scan ~= scan or not Snacks.image.terminal.env().placeholders then
      return
    end
    Snacks.image.doc.find_visible(state.buf, function(images)
      if active ~= state or state.scan ~= scan then
        return
      end
      local seen = {}
      for _, image in ipairs(images) do
        -- Mermaid and math stay in browser preview.
        if image.type == "image" then
          seen[image.id] = true
          local placement = state.images[image.id]
          if placement and placement.img.src ~= image.src then
            placement:close()
            placement = nil
          end
          if placement then
            placement.opts.pos, placement.opts.range = image.pos, image.range
            placement:update()
          else
            state.images[image.id] = Snacks.image.placement.new(state.buf, image.src, {
              inline = true,
              pos = image.pos,
              range = image.range,
              max_width = 80,
              max_height = 40,
            })
          end
        end
      end
      for id, placement in pairs(state.images) do
        if not seen[id] then
          placement:close()
          state.images[id] = nil
        end
      end
    end)
  end)
end

function M.refresh()
  local buf, win = vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win()
  if active then
    if win == active.win.win and buf == active.buf and vim.bo[buf].filetype == "markdown" then
      return
    end
    -- Leave pickers, completion windows, and other temporary floats alone.
    if win ~= active.win.win and vim.api.nvim_win_get_config(win).relative ~= "" then
      return
    end
    if win == active.win.win and buf ~= active.buf and vim.api.nvim_win_is_valid(active.parent) then
      vim.api.nvim_win_set_buf(active.parent, buf)
    end
    active.win:close()
  end
  if
    vim.bo[buf].filetype ~= "markdown"
    or vim.bo[buf].buftype ~= ""
    or vim.b[buf].nv_markdown_source
    or vim.api.nvim_win_get_config(0).relative ~= ""
  then
    return
  end

  local state = { buf = buf, parent = vim.api.nvim_get_current_win(), images = {}, scan = 0, windows = {}, source = {} }
  for _, existing in ipairs(vim.fn.win_findbuf(buf)) do
    state.windows[existing] = true
  end
  for option in pairs(reading_options) do
    state.source[option] = vim.wo[option]
  end
  local view = vim.fn.winsaveview()
  state.cursor = { view.lnum, view.col }
  active = state
  state.win = Snacks.win({
    show = false,
    buf = buf,
    enter = true,
    fixbuf = false,
    minimal = false,
    width = 80,
    height = 0,
    border = "none",
    backdrop = 40,
    keys = { q = false }, -- Preserve native recording and buffer-local mappings.
    wo = reading_options,
    on_close = function(window)
      if active == state then
        active = nil
      end
      if
        window:win_valid()
        and vim.api.nvim_win_is_valid(state.parent)
        and vim.api.nvim_win_get_buf(state.parent) == vim.api.nvim_win_get_buf(window.win)
      then
        vim.api.nvim_win_set_cursor(state.parent, vim.api.nvim_win_get_cursor(window.win))
      end
      if not window:win_valid() then
        -- Keep the last reading cursor if an external close invalidated the window.
        if vim.api.nvim_win_is_valid(state.parent) and vim.api.nvim_win_get_buf(state.parent) == buf then
          state.cursor[1] = math.min(state.cursor[1], vim.api.nvim_buf_line_count(buf))
          vim.api.nvim_win_set_cursor(state.parent, state.cursor)
        end
      end
      -- External :close invokes on_close without Snacks' close() cleanup.
      -- A second close is harmless when the toggle already performed it.
      vim.schedule(function()
        window:close()
      end)
      clear_images(state)
      if vim.api.nvim_buf_is_valid(buf) then
        -- Closing or leaving reading view remembers source mode for this buffer.
        vim.b[buf].nv_markdown_source = true
        require("markview.actions").disable(buf)
        -- A split created from the float inherits its options. Existing source
        -- windows stay untouched; new source splits recover native options.
        for _, source_win in ipairs(vim.fn.win_findbuf(buf)) do
          if not state.windows[source_win] and vim.api.nvim_win_get_config(source_win).relative == "" then
            for option, value in pairs(state.source) do
              vim.wo[source_win][option] = value
            end
          end
        end
      end
    end,
  })
  state.win:show()
  state.win:on({ "CursorMoved", "CursorMovedI" }, function(window)
    if vim.api.nvim_get_current_win() == window.win then
      state.cursor = vim.api.nvim_win_get_cursor(window.win)
    end
  end, { buf = true })
  vim.fn.winrestview(view)
  local markview = require("markview.actions")
  markview.attach(buf)
  -- Attach queues a query reset. Enable after it, and never after closing.
  vim.schedule(function()
    if active ~= state then
      return
    end
    markview.enable(buf)
    update_images()
  end)
end

function M.toggle()
  local buf = vim.api.nvim_get_current_buf()
  if active and active.buf == buf then
    active.win:close()
  else
    vim.b[buf].nv_markdown_source = false
    M.refresh()
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup("nv.markdown", { clear = true })
  vim.api.nvim_create_autocmd({ "FileType", "BufEnter", "WinEnter" }, {
    group = group,
    desc = "Open Markdown in reading mode unless source mode was selected",
    callback = vim.schedule_wrap(M.refresh),
  })
  vim.api.nvim_create_autocmd({ "WinScrolled", "WinResized", "TextChanged", "TextChangedI", "BufWritePost" }, {
    group = group,
    desc = "Refresh images in the active Markdown reading view",
    callback = Snacks.util.debounce(update_images, { ms = 100 }),
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    desc = "Close reading view when its document is removed",
    callback = function(ev)
      if active and active.buf == ev.buf then
        local state = active
        active = nil
        clear_images(state)
        -- Do not change windows while Neovim is deleting the buffer.
        vim.schedule(function()
          state.win:close()
        end)
      end
    end,
  })
end

return M
