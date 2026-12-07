local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({
    preset = "minimal",
    treesitter_parsers = { "lua" },
})

local config = require("vellum.config")
local state = require("vellum.state")

assert(config.preset == "minimal", "preset was not recorded")
assert(#config.treesitter_parsers == 1 and config.treesitter_parsers[1] == "lua", "explicit parsers did not win")
assert(state.plugins.dashboard == nil, "minimal should not include dashboard")
assert(vim.tbl_count(state.plugins) == 17, "explicit parsers should not change the preset plugin set")

print("vellum preset parsers ok")
vim.cmd("qa!")
