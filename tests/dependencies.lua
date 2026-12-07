local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({ preset = "minimal", plugins = false })

local state = require("vellum.state")

state.plugins.dependency_demo = {
    "owner/dependency-demo",
    lazy = false,
    dependencies = {
        { "owner/enabled-dep" },
    },
}

local specs
local load
local pack_add = vim.pack.add
local pack_get = vim.pack.get
local packadd = vim.cmd.packadd
vim.pack.add = function(registered, opts)
    specs = registered
    load = opts.load
end
vim.pack.get = function()
    return {}
end

local packadd_calls = {}
vim.cmd.packadd = function(name)
    packadd_calls[#packadd_calls + 1] = name
end

require("vellum.plugins.pack")

local demo_spec
for _, spec in ipairs(specs) do
    if spec.data.pretty_name == "dependency_demo" then
        demo_spec = spec
        break
    end
end
assert(demo_spec ~= nil, "the dependency demo section was not registered")
demo_spec.name = "dependency-demo"

local path = vim.fn.tempname()
vim.fn.mkdir(path, "p")
load({ path = path, spec = demo_spec })

assert(vim.tbl_contains(packadd_calls, "enabled-dep"), "an enabled dependency was not loaded")
assert(vim.tbl_contains(packadd_calls, "dependency-demo"), "the parent plugin was not loaded")
assert(state.profile.plugins["enabled-dep"] == "loaded", "the enabled dependency was not marked loaded")

vim.fn.delete(path, "rf")
vim.pack.add = pack_add
vim.pack.get = pack_get
vim.cmd.packadd = packadd

print("vellum dependencies ok")
vim.cmd("qa!")
