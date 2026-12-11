vim.api.nvim_create_user_command("Task", function(opts)
  require("nv.task").run(opts.fargs)
end, { nargs = "+", desc = "Run a command beside the editor" })

vim.api.nvim_create_user_command("Just", function(opts)
  require("nv.just").run(opts.fargs)
end, {
  nargs = "*",
  desc = "Run a just recipe beside the editor",
  complete = function(...) return require("nv.just").complete(...) end,
})
