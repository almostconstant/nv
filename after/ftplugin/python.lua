local descriptions = {
  ["]m"] = "Next function/class start",
  ["[m"] = "Previous function/class start",
  ["]M"] = "Next function/class end",
  ["[M"] = "Previous function/class end",
  ["]]"] = "Next top-level function/class start",
  ["[["] = "Previous top-level function/class start",
  ["]["] = "Next top-level function/class end",
  ["[]"] = "Previous top-level function/class end",
}

-- Keep native mapping options and script IDs; its ftplugin owns cleanup.
for _, mode in ipairs({ "n", "x", "o" }) do
  for lhs, desc in pairs(descriptions) do
    local mapping = vim.fn.maparg(lhs, mode, false, true)
    if mapping.buffer == 1 and mapping.rhs and mapping.rhs:find("Python_jump", 1, true) then
      mapping.desc = desc
      vim.fn.mapset(mode, false, mapping)
    end
  end
end
