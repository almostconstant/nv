local M = {}

function M.render()
  local parts = {}
  local current = vim.api.nvim_get_current_tabpage()
  for index, tab in ipairs(vim.api.nvim_list_tabpages()) do
    local buf = vim.api.nvim_win_get_buf(vim.api.nvim_tabpage_get_win(tab))
    local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":t")
    if name == "" then name = "[No Name]" end
    local icon = require("mini.icons").get("filetype", vim.bo[buf].filetype)
    local highlight = tab == current and "TabLineSel" or "TabLine"
    parts[#parts + 1] = "%" .. index .. "T%#" .. highlight .. "# " .. icon .. " "
      .. name:gsub("%%", "%%%%") .. (vim.bo[buf].modified and " +" or "") .. " "
  end
  return table.concat(parts) .. "%T%#TabLineFill#%="
end

return M
