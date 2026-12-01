local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

vim.g.mapleader = ","
vim.g.maplocalleader = ";"

require("vellum").setup({ plugins = false })

assert(vim.g.mapleader == ",", "setup() overwrote a pre-set mapleader")
assert(vim.g.maplocalleader == ";", "setup() overwrote a pre-set maplocalleader")
assert(require("vellum.config").leader == ",", "config.leader does not reflect the effective leader")
assert(require("vellum.config").localleader == ";", "config.localleader does not reflect the effective localleader")

print("vellum leader ok")
vim.cmd("qa!")
