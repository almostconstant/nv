local realm = require("realm")

vim.api.nvim_create_user_command("Realm", realm.command, {
	nargs = "*",
	desc = "Open a realm map, browse directories or set the tab working directory",
	complete = realm.complete,
})

local group = vim.api.nvim_create_augroup("nv.realm", { clear = true })
vim.api.nvim_create_autocmd({ "BufEnter", "BufFilePost", "BufWritePost" }, {
	group = group,
	desc = "Cache realm breadcrumb for file buffers",
	callback = function(ev) realm.update_buffer(ev.buf) end,
})
vim.api.nvim_create_autocmd("OptionSet", {
	group = group, pattern = "buftype",
	desc = "Refresh realm breadcrumb when buffer type changes",
	-- OptionSet supplies buf=0; the affected buffer is current during the callback.
	callback = function() realm.update_buffer(vim.api.nvim_get_current_buf()) end,
})
vim.api.nvim_create_autocmd("BufWipeout", {
	group = group,
	desc = "Discard cached realm breadcrumb",
	callback = function(ev) realm.forget_buffer(ev.buf) end,
})

realm.startup()
