local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

local vellum = require("vellum")

local ok, err = pcall(vellum.setup, {
    preset = "minimal",
    plugins = false,
    plugin_overrides = {
        telescope = function()
            error("override boom")
        end,
    },
})
assert(not ok, "setup() accepted a failing plugin override")
assert(
    tostring(err):find('plugin_overrides["telescope"]', 1, true) ~= nil,
    "the override error is missing its plugin name: " .. tostring(err)
)

local pack_add = vim.pack.add
local pack_get = vim.pack.get
vim.pack.add = function() end
vim.pack.get = function()
    return {}
end

local calls = {}
vellum.setup({
    preset = "minimal",
    plugins = {
        demo = {
            "owner/demo",
            opts = { base = true },
        },
        user_new = {
            "owner/user-new",
        },
    },
    plugin_overrides = {
        telescope = function(section)
            section.opts = { overridden = true }
            return section
        end,
        dashboard = function()
            calls.dashboard = true
        end,
        ["blink-cmp"] = function()
            calls.blink = true
        end,
        demo = function(section)
            section.opts.user = true
        end,
        user_new = function(_, config)
            assert(config == require("vellum.config"), "override did not receive the config")
            return { "owner/replacement" }
        end,
    },
})

local state = require("vellum.state")

assert(state.plugins.telescope.opts.overridden == true, "the selected plugin override did not run")
assert(state.plugins.telescope.cmd == "Telescope", "the override lost the default section fields")
assert(calls.dashboard == nil, "plugin_overrides ran for a preset-excluded plugin")
assert(calls.blink == nil, "plugin_overrides ran for an excluded LSP plugin")
assert(state.plugins.dashboard == nil, "an override enabled a preset-excluded plugin")
assert(state.plugins.demo.opts.base == true and state.plugins.demo.opts.user == true, "new section override failed")
assert(state.plugins.user_new[1] == "owner/replacement", "an override return value did not replace the section")

vim.pack.add = pack_add
vim.pack.get = pack_get

print("vellum plugin overrides ok")
vim.cmd("qa!")
