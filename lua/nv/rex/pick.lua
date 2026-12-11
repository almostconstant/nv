local valid = require("nv.rex")._valid
local cli = require("nv.rex.cli")
local M = {}

local function fail(kind, message)
	return nil, { op = "block", kind = kind, message = message }
end

local function preview(buf, item)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, item.details)
end

local function select_block(pick, items, refs)
	return vim.async.await(function(done)
		local selected, running, closed
		local function choose(item)
			selected = item.index
		end
		vim.schedule(function()
			if closed then return end
			if pick.is_picker_active() then return done(fail("conflict", "Another picker is active")) end
			running = true
			local ok = pcall(pick.start, {
				mappings = { choose_in_split = "", choose_in_vsplit = "", choose_in_tabpage = "", choose_marked = "" },
				source = { name = "Rex terminals", items = items, choose = choose, preview = preview,
					show = pick.default_show, choose_marked = function() end },
			})
			running = false
			if closed then return closed() end
			if not ok then return done(fail("failed", "Mini Pick failed")) end
			-- A programmatic stop can return the highlighted item without choosing it.
			if not selected then return done(fail("cancelled", "No terminal was chosen")) end
			done(refs[selected])
		end)
		return { close = function(_, callback)
			closed = callback
			if not running then return callback() end
			vim.schedule(function()
				if running and pick.is_picker_active() and pick.get_picker_opts().source.choose == choose then
					pick.stop()
				end
			end)
		end }
	end)
end

function M.block(r, opts)
	if opts == nil then opts = {} end
	if not valid(r) or type(opts) ~= "table" or opts.session ~= nil and not valid(r, opts.session, "session")
		or opts.filter ~= nil and type(opts.filter) ~= "function" then
		return cli.fail("block", "invalid_argument")
	end
	local ok, pick = pcall(require, "mini.pick")
	if not ok then return fail("unavailable", "Mini Pick is unavailable") end
	local scope, filter = opts.session, opts.filter
	local sessions, err = r:sessions()
	if not sessions then err.op = "block"; return nil, err end
	if scope then
		sessions = vim.tbl_filter(function(s) return s.ref == scope end, sessions)
		if #sessions == 0 then return cli.fail("block", "stale_target", scope) end
	end
	local items, refs = {}, {}
	for _, session in ipairs(sessions) do
		local blocks, why = r:blocks(session.ref)
		if not blocks then why.op = "block"; return nil, why end
		for _, block in ipairs(blocks) do
			if block.window and block.creator == "com.superlogical.terminal" then
				block.session = session
				local ref = block.ref
				local details = { vim.fn.strtrans(session.label or ""), vim.fn.strtrans(block.label or ""),
					session.ref.id, ref.id }
				local success, keep = true, true
				if filter then success, keep = pcall(filter, block) end
				if not success then return fail("failed", "The terminal filter failed") end
				if keep then
					-- Mini Pick copies its items. Keep the original refs separately.
					table.insert(refs, ref)
					table.insert(items, { index = #refs, text = table.concat(details, "  "), details = details })
				end
			end
		end
	end
	if #items == 0 then return fail("not_found", "No matching terminal") end
	return select_block(pick, items, refs)
end

return M
