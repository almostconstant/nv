local targets = require("nv.rex.targets")
local region = require("nv.region")
local M = {}

local function warn(message)
	vim.notify(message, vim.log.levels.WARN)
end

local function report(err)
	local message = err.message
	if err.outcome_unknown then
		message = message .. ". Input may have arrived. Check the receiver before trying again."
	end
	warn(message)
end

function M.choose(name)
	return vim.async.run(function()
		local r, err = require("nv.rex").connect()
		if not r then return report(err) end
		local block, pick_err = require("nv.rex.pick").block(r)
		if not block then return report(pick_err) end
		local pair, bind_err = targets.set(name, r, block)
		if not pair then return report(bind_err) end
		return pair
	end)
end

function M.paste(name)
	return vim.async.run(function()
		local pair, err = targets.get(name)
		if not pair then return report(err) end
		local text, read_err = region.selection()
		if not text then return report(read_err) end
		if text == "" or text:find("[%z\1-\8\11-\31\127]") then
			return warn("Select nonempty text without ASCII controls other than tab and LF")
		end
		local r, block = pair.server, pair.block
		local prompt = "Paste into " .. block.session.id .. "\n" .. block.id .. "?"
		if vim.fn.confirm(prompt, "&Paste\n&Cancel", 2) ~= 1 then return end
		local info, inspect_err = r:inspect(block, { "modes" })
		if not info then return report(inspect_err) end
		local modes = info.values.modes
		local paste = vim.iter(modes and modes.modes or {}):find(function(mode)
			return mode.name == "bracketed_paste"
		end)
		if not paste or paste.set ~= true then return warn("Bracketed paste is off or unknown") end
		local ok, paste_err = r:paste(block, text)
		if not ok then return report(paste_err) end
		return true
	end)
end

function M.snapshot(name, max_bytes)
	return vim.async.run(function()
		local pair, err = targets.get(name)
		if not pair then return report(err) end
		local snapshot, capture_err = pair.server:capture(pair.block, { max_bytes = max_bytes })
		if not snapshot then return report(capture_err) end
		local buf = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(snapshot.text, "\n", { plain = true }))
		vim.bo[buf].modifiable = false
		vim.bo[buf].bufhidden = "wipe"
		local win = vim.api.nvim_open_win(buf, true, { split = "below" })
		vim.wo[win].winbar = "Rex snapshot · truncated = " .. tostring(snapshot.truncated)
		return buf
	end)
end

return M
