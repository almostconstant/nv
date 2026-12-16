-- Run through tests/config.sh with the full plugin configuration loaded.
local function check()
	local surface = vim.o.background == "light" and 0xe6e9ef or 0x313244
	for _, group in ipairs({ "NormalFloat", "FloatBorder", "FloatTitle", "NvFloatAttention" }) do
		assert(vim.api.nvim_get_hl(0, { name = group, link = false }).bg == surface, group .. " uses float background")
	end
	local row = vim.api.nvim_get_hl(0, { name = "NvFloatCursorLine" })
	assert(row.bg and row.bg ~= surface, "Keep cursor row distinct")
	for target, groups in pairs({
		NormalFloat = { "MiniFilesNormal", "MiniFilesTitle", "MiniPickNormal", "MiniClueDescSingle" },
		FloatBorder = { "MiniFilesBorder", "MiniPickBorder", "MiniClueBorder", "MiniClueSeparator" },
		FloatTitle = { "MiniFilesTitleFocused", "MiniPickBorderText", "MiniPickPrompt", "MiniClueTitle", "MiniClueDescGroup", "MiniClueNextKey" },
		NvFloatAttention = { "MiniFilesBorderModified", "MiniPickBorderBusy", "MiniClueNextKeyWithPostkeys" },
		NvFloatCursorLine = { "MiniFilesCursorLine", "MiniPickMatchCurrent", "MiniPickPreviewLine" },
	}) do
		for _, group in ipairs(groups) do
			assert(vim.api.nvim_get_hl(0, { name = group }).link == target, group .. " must link to " .. target)
		end
	end
	for _, group in ipairs({ "StatusLine", "StatusLineNC" }) do
		local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
		assert(hl.fg and not hl.bg and not hl.reverse, group .. " must have text but no background")
	end
	for _, group in ipairs({ "TabLine", "TabLineSel" }) do
		local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
		assert(hl.fg and hl.bg and hl.fg ~= hl.bg, group .. " must be a colored box")
	end
	for group, target in pairs({
		TabLineFill = "StatusLine",
		WinBar = "StatusLine",
		WinBarNC = "StatusLineNC",
	}) do
		assert(vim.deep_equal(vim.api.nvim_get_hl(0, { name = group, link = false }), vim.api.nvim_get_hl(0, { name = target, link = false })), group .. " must match statusline styling")
	end
	assert(vim.o.cmdheight == 1, "Keep the command-line gap")
	assert(vim.o.winbar == " %<%{v:lua.require'nv.realm'.path()} %m", "Use scoped breadcrumbs with normal file fallback")
	assert(vim.o.tabline == "%!v:lua.require'nv.tabline'.render()" and vim.o.showtabline == 1, "Use tabs-only labels, hidden with one tab")
	assert(vim.o.statusline == vim.api.nvim_get_option_info2("statusline", {}).default, "Use Neovim's default statusline")
end

vim.cmd("noautocmd setlocal filetype=lua")
vim.api.nvim_buf_set_name(0, vim.fn.getcwd() .. "/lua/nv/tabline.lua")
assert(vim.api.nvim_eval_statusline(vim.o.winbar, { winid = 0, maxwidth = 240 }).str:find("lua › nv › tabline.lua", 1, true), "Render path separators as breadcrumbs")
check()
for _, background in ipairs({ "light", "dark" }) do
	vim.o.background = background
	check()
	vim.cmd.colorscheme("default")
	assert(vim.api.nvim_get_hl(0, { name = "StatusLine", link = false }).bg, "Restore default statusline background")
	assert(vim.api.nvim_get_hl(0, { name = "MiniPickPrompt" }).link ~= "FloatTitle", "Restore Mini's default prompt")
	vim.cmd.colorscheme("catppuccin")
	check()
end
