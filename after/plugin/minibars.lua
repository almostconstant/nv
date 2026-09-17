local statusline = require("mini.statusline")

local function active_statusline()
	local mode, mode_hl = statusline.section_mode({ trunc_width = 120 })

	return statusline.combine_groups({
		{ hl = mode_hl, strings = { mode } },
		{
			hl = "StatusLine",
			strings = {
				statusline.section_git({ trunc_width = 40 }),
				statusline.section_diagnostics({ trunc_width = 75 }),
			},
		},
		"%<",
		{ hl = "StatusLine", strings = { statusline.section_filename({ trunc_width = 140 }) } },
		"%=",
		{
			hl = "StatusLine",
			strings = {
				statusline.section_searchcount({ trunc_width = 75 }),
				statusline.section_location({ trunc_width = 75 }),
			},
		},
	})
end

statusline.setup({ content = { active = active_statusline }, use_icons = false })
require("mini.tabline").setup({ show_icons = false })
