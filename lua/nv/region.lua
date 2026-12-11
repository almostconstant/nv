local M = {}
local modes = { char = "v", line = "V", block = "\22" }

local function invalid(op)
	return nil, { op = op, kind = "invalid_argument", message = "Expected a valid region without NUL" }
end

local function read(op, first, last, mode, exclusive)
	if not mode or mode == "" then return invalid(op) end
	local ok, rows = pcall(vim.fn.getregion, vim.fn.getpos(first), vim.fn.getpos(last),
		{ type = mode, exclusive = exclusive })
	if not ok or #rows == 0 then return invalid(op) end
	for _, row in ipairs(rows) do
		-- Neovim 0.13 represents an embedded NUL as LF within a row.
		if row:find("[%z\n]") then return invalid(op) end
	end
	return table.concat(rows, "\n")
end

function M.motion(kind)
	-- The operator marks are already inclusive, even with selection=exclusive.
	return read("motion", "'[", "']", modes[kind], false)
end

function M.selection()
	return read("selection", "'<", "'>", vim.fn.visualmode())
end

return M
