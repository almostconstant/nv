local icons = require("mini.icons")
local statusline = require("mini.statusline")

icons.setup()

local function active_statusline()
	local mode, mode_hl = statusline.section_mode({ trunc_width = 120 })
	local file_icon = icons.get("file", vim.api.nvim_buf_get_name(0))

	return statusline.combine_groups({
		{ hl = mode_hl, strings = { mode } },
		{ hl = "MiniStatuslineModeReplace", strings = { "%{reg_recording() == '' ? '' : 'REC @' . reg_recording()}" } },
		{
			hl = "StatusLine",
			strings = {
				statusline.section_git({ trunc_width = 40 }),
				statusline.section_diagnostics({ trunc_width = 75 }),
			},
		},
		"%<",
		{ hl = "StatusLine", strings = { file_icon, "%f %m%r" } },
		"%=",
		{ hl = "StatusLine", strings = { statusline.section_searchcount({ trunc_width = 75 }) } },
		{
			hl = "StatusLine",
			strings = {
				"%{&fileencoding == '' ? &encoding : &fileencoding}",
				vim.bo.filetype ~= "" and ("[" .. icons.get("filetype", vim.bo.filetype) .. " %{&filetype}]") or "",
			},
		},
		{
			hl = "NvStatuslineInfo",
			strings = {
				"%{&expandtab ? '␣ ' . shiftwidth() : '⇥ ' . &tabstop}",
			},
		},
		{ hl = "NvStatuslinePosition", strings = { "Ln %l/%L  Col %c  %p%%" } },
	})
end

statusline.setup({ content = { active = active_statusline }, use_icons = true })
vim.o.winbar = " %<%{substitute(expand('%:~:.'), '/', ' › ', 'g')} %m"
vim.o.tabline = "%!v:lua.require'nv.tabline'.render()"

local function soften_statusline()
	local light = vim.o.background == "light"
	vim.api.nvim_set_hl(0, "StatusLine", { fg = light and "#4c4f69" or "#cdd6f4", bg = "NONE" })
	vim.api.nvim_set_hl(0, "StatusLineNC", { fg = light and "#6c6f85" or "#a6adc8", bg = "NONE" })
	vim.api.nvim_set_hl(0, "WinBar", { link = "StatusLine" })
	vim.api.nvim_set_hl(0, "WinBarNC", { link = "StatusLineNC" })
	vim.api.nvim_set_hl(0, "NvStatuslineInfo", {
		fg = light and "#4c4f69" or "#cdd6f4",
		bg = light and "#ccd0da" or "#313244",
	})
	vim.api.nvim_set_hl(0, "NvStatuslinePosition", {
		fg = "#1e1e2e",
		bg = light and "#7287fd" or "#b4befe",
		bold = true,
	})
	vim.api.nvim_set_hl(0, "TabLine", { link = "NvStatuslineInfo" })
	vim.api.nvim_set_hl(0, "TabLineSel", { link = "NvStatuslinePosition" })
	vim.api.nvim_set_hl(0, "TabLineFill", { link = "StatusLine" })
	local colors = {
		Normal = light and "#7287fd" or "#b4befe",
		Insert = light and "#40a02b" or "#a6e3a1",
		Visual = light and "#8839ef" or "#cba6f7",
		Replace = light and "#d20f39" or "#f38ba8",
		Command = light and "#df8e1d" or "#f9e2af",
		Other = light and "#179299" or "#94e2d5",
	}
	for mode, color in pairs(colors) do
		vim.api.nvim_set_hl(0, "MiniStatuslineMode" .. mode, { fg = color, bg = "NONE", bold = true })
	end
end

vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("nv.statusline", { clear = true }),
	desc = "Apply statusline accents and matching native tab colors",
	callback = soften_statusline,
})
soften_statusline()

vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
	group = vim.api.nvim_create_augroup("nv.statusline-recording", { clear = true }),
	desc = "Refresh macro indicator after recording state changes",
	callback = function()
		vim.schedule(vim.cmd.redrawstatus)
	end,
})
