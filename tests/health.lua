local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({ plugins = false })

vim.cmd("checkhealth vellum")
local report = table.concat(vim.api.nvim_buf_get_lines(vim.api.nvim_get_current_buf(), 0, -1, false), "\n")
assert(not report:find("ERROR", 1, true), "checkhealth vellum reported an error:\n" .. report)

print("vellum health ok")
vim.cmd("qa!")
