require("mini.icons").setup()
vim.o.winbar = " %<%{v:lua.require'nv.realm'.path()} %m"
vim.o.tabline = "%!v:lua.require'nv.tabline'.render()"

local function style_bars()
	local light = vim.o.background == "light"
	vim.api.nvim_set_hl(0, "StatusLine", { fg = light and "#4c4f69" or "#cdd6f4", bg = "NONE" })
	vim.api.nvim_set_hl(0, "StatusLineNC", { fg = light and "#6c6f85" or "#a6adc8", bg = "NONE" })
	vim.api.nvim_set_hl(0, "WinBar", { link = "StatusLine" })
	vim.api.nvim_set_hl(0, "WinBarNC", { link = "StatusLineNC" })
	vim.api.nvim_set_hl(0, "TabLine", {
		fg = light and "#4c4f69" or "#cdd6f4",
		bg = light and "#ccd0da" or "#313244",
	})
	vim.api.nvim_set_hl(0, "TabLineSel", {
		fg = "#1e1e2e",
		bg = light and "#7287fd" or "#b4befe",
		bold = true,
	})
	vim.api.nvim_set_hl(0, "TabLineFill", { link = "StatusLine" })
end

vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("nv.bars", { clear = true }),
	desc = "Style native statusline, winbar and tabs",
	callback = style_bars,
})
style_bars()
