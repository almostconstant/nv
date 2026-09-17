local icons = require("mini.icons")
local statusline = require("mini.statusline")

icons.setup()

local function active_statusline()
	local mode, mode_hl = statusline.section_mode({ trunc_width = 120 })
	local file_icon = icons.get("file", vim.api.nvim_buf_get_name(0))

	return statusline.combine_groups({
		{ hl = mode_hl, strings = { mode } },
		{
			hl = "StatusLine",
			strings = {
				statusline.section_git({ trunc_width = 40 }),
				statusline.section_diagnostics({ trunc_width = 75 }),
				statusline.section_lsp({ trunc_width = 75 }),
			},
		},
		"%<",
		{ hl = "StatusLine", strings = { file_icon, statusline.section_filename({ trunc_width = 140 }) } },
		"%=",
		{
			hl = "StatusLine",
			strings = {
				statusline.section_searchcount({ trunc_width = 75 }),
				"%l:%c",
			},
		},
	})
end

statusline.setup({ content = { active = active_statusline }, use_icons = true })
require("mini.tabline").setup({ show_icons = true })
