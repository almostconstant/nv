-- Run through tests/config.sh with the full plugin configuration loaded.
local function check()
	for _, group in ipairs({ "StatusLine", "StatusLineNC", "MiniStatuslineModeNormal", "MiniStatuslineModeInsert", "MiniStatuslineModeVisual", "MiniStatuslineModeReplace" }) do
		local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
		assert(hl.fg and not hl.bg and not hl.reverse, group .. " must have text but no background")
	end
	for _, group in ipairs({ "NvStatuslineInfo", "NvStatuslinePosition" }) do
		local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
		assert(hl.fg and hl.bg and hl.fg ~= hl.bg, group .. " must be a colored box")
	end
	for group, target in pairs({
		TabLine = "NvStatuslineInfo",
		TabLineSel = "NvStatuslinePosition",
		TabLineFill = "StatusLine",
		WinBar = "StatusLine",
		WinBarNC = "StatusLineNC",
	}) do
		assert(vim.deep_equal(vim.api.nvim_get_hl(0, { name = group, link = false }), vim.api.nvim_get_hl(0, { name = target, link = false })), group .. " must match statusline styling")
	end
	assert(vim.o.cmdheight == 1, "Keep the command-line gap")
	assert(vim.o.winbar == " %<%{substitute(expand('%:~:.'), '/', ' › ', 'g')} %m", "Show relative file breadcrumbs at window top")
	assert(vim.o.tabline == "%!v:lua.require'nv.tabline'.render()" and vim.o.showtabline == 1, "Use tabs-only labels, hidden with one tab")
	local line = MiniStatusline.config.content.active()
	assert(line:find("Ln %l/%L  Col %c  %p%%", 1, true), "Show explicit cursor position")
	assert(line:find("%=", 1, true) < assert(line:find("%{&filetype}", 1, true)), "Show bracketed filetype on the right")
	assert(line:find("%f %m%r", 1, true), "Use relative filename and preserve buffer flags")
end

local function rendered()
	return vim.api.nvim_eval_statusline(MiniStatusline.config.content.active(), { maxwidth = 240 }).str
end

assert(require("treesitter-context").config.enable, "Enable sticky Tree-sitter context")
assert(not rendered():find(require("mini.icons").get("filetype", "lua"), 1, true), "No filetype icon when unset")
vim.cmd("noautocmd setlocal filetype=lua")
vim.api.nvim_buf_set_name(0, vim.fn.getcwd() .. "/lua/nv/tabline.lua")
assert(vim.api.nvim_eval_statusline(vim.o.winbar, { winid = 0, maxwidth = 240 }).str:find("lua › nv › tabline.lua", 1, true), "Render path separators as breadcrumbs")
assert(rendered():find("[" .. require("mini.icons").get("filetype", "lua") .. " lua]", 1, true), "Bracket filetype icon and name together")

for _, encoding in ipairs({ "", "utf-8", "latin1" }) do
	vim.bo.fileencoding = encoding
	local text = rendered()
	local expected = encoding == "" and vim.o.encoding or encoding
	assert(assert(text:find(expected, 1, true)) < assert(text:find("[" .. require("mini.icons").get("filetype", "lua") .. " lua]", 1, true)), "Show effective encoding before filetype")
end
vim.bo.fileencoding = ""

vim.bo.expandtab = true
vim.bo.shiftwidth = 2
assert(rendered():find("␣ 2", 1, true), "Show space indentation width")
vim.bo.shiftwidth = 0
vim.bo.tabstop = 8
assert(rendered():find("␣ 8", 1, true), "Resolve zero shiftwidth through tabstop")
vim.bo.expandtab = false
assert(rendered():find("⇥ 8", 1, true), "Show tab display width")
assert(not rendered():find("REC @", 1, true), "Hide recording indicator when idle")
vim.cmd.normal({ "qq", bang = true })
assert(rendered():find("REC @q", 1, true), "Show active recording register")
vim.cmd.normal({ "q", bang = true })
assert(not rendered():find("REC @", 1, true), "Hide indicator after recording stops")

check()
for _, background in ipairs({ "light", "dark" }) do
	vim.o.background = background
	vim.cmd.colorscheme("catppuccin")
	check()
end
