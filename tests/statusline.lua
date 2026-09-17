-- Run through tests/config.sh with the full plugin configuration loaded.
local function check()
	for _, group in ipairs({ "StatusLine", "StatusLineNC", "MiniStatuslineModeNormal", "MiniStatuslineModeInsert", "MiniStatuslineModeVisual", "MiniStatuslineModeReplace" }) do
		local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
		assert(hl.fg and not hl.bg and not hl.reverse, group .. " must have text but no background")
	end
	assert(vim.o.cmdheight == 1, "Keep the command-line gap")
	local line = MiniStatusline.config.content.active()
	assert(line:find("Ln %l/%L  Col %c  %p%%", 1, true), "Show explicit cursor position")
	assert(line:find("%=", 1, true) < assert(line:find("%y", 1, true)), "Show bracketed filetype on the right")
	assert(line:find("%f %m%r", 1, true), "Use relative filename and preserve buffer flags")
end

check()
for _, background in ipairs({ "light", "dark" }) do
	vim.o.background = background
	vim.cmd.colorscheme("catppuccin")
	check()
end
