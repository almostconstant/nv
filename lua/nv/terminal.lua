local M = {}

function M.cwd()
  return vim.fn.haslocaldir(-1, 0) == 1 and vim.fn.getcwd(-1, 0) or vim.fn.getcwd()
end

return M
