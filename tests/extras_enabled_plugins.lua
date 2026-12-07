local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)
vim.opt.rtp:prepend(vim.fs.joinpath(root, "tests", "fixtures"))

require("vellum").setup({
    preset = "minimal",
    extras = { "lang.demo_enabled" },
    disabled_plugins = { "demo_disabled" },
    plugins = {
        user_demo = {
            "owner/user-demo",
        },
    },
})

local config = require("vellum.config")
local state = require("vellum.state")

assert(state.plugins.demo_extra ~= nil, "an extra-defined section was not enabled")
assert(state.plugins.demo_disabled == nil, "the final disabled_plugins did not win")
assert(state.plugins.demo_extra.opts.extra == true, "extra plugin opts are missing")
assert(state.plugins.user_demo ~= nil, "a user-defined section was not enabled")
assert(state.plugins.fidget ~= nil, "enabled_plugins did not select an existing definition")
assert(state.plugins["not-a-plugin"] == nil, "enabled_plugins created an unknown plugin")
assert(state.plugins["grug-far"] == nil, "an extra section override enabled an excluded plugin")
assert(state.plugins.telescope ~= nil, "an included plugin lost its section")
assert(state.plugins.telescope.opts.extra == true, "an extra section override was not merged")
assert(vim.tbl_contains(config.extra_enabled_plugins, "fidget"), "enabled_plugins was not recorded")

print("vellum extras enabled_plugins ok")
vim.cmd("qa!")
