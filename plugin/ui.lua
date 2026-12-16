-- Remote editors start headless and acquire their first UI later.
vim.api.nvim_create_autocmd("UIEnter", {
  once = true,
  callback = function()
    require("vim._core.ui2").enable()
  end,
})

local image
local function clear_image()
  if image then
    vim.ui.img.del(image)
    image = nil
  end
end

vim.api.nvim_create_user_command("Image", function(opts)
  if opts.args == "" then return clear_image() end

  -- Kitty's direct transfer blocks the terminal for large files.
  local stat = vim.uv.fs_stat(opts.args)
  if not stat or stat.type ~= "file" or stat.size > 4 * 1024 * 1024 then
    return vim.notify("Image: expected a local PNG up to 4 MiB", vim.log.levels.WARN)
  end
  local data = vim.fn.readblob(opts.args)
  if data:sub(1, 8) ~= "\137PNG\r\n\26\n" then
    return vim.notify("Image: not a PNG", vim.log.levels.WARN)
  end
  if not vim.ui.img._supported() then
    return vim.notify("Image: Kitty graphics unavailable", vim.log.levels.WARN)
  end
  clear_image()
  image = vim.ui.img.set(data)
end, { nargs = "?", complete = "file", desc = "Show a PNG with Kitty graphics, or clear it without a path" })

vim.api.nvim_create_autocmd({ "BufLeave", "VimLeavePre" }, { callback = clear_image })
