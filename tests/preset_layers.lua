local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

local config = require("vellum.config")

local expected = {
    minimal = 17,
    balanced = 29,
    full = 29,
    vscode = 4,
}
for name, count in pairs(expected) do
    local plugins, err = config.resolve_preset(name)
    assert(plugins ~= nil, err)
    assert(#plugins == count, ("preset %s resolved to %d plugins, expected %d"):format(name, #plugins, count))
end

local minimal = config.resolve_preset("minimal")
local balanced = config.resolve_preset("balanced")
local vscode = config.resolve_preset("vscode")
assert(vim.tbl_contains(minimal, "telescope"), "minimal is missing telescope")
assert(vim.tbl_contains(balanced, "dashboard"), "balanced did not extend minimal")
assert(not vim.tbl_contains(minimal, "dashboard"), "minimal should not include dashboard")
assert(not vim.tbl_contains(balanced, "blink-cmp"), "LSP plugins must not be baked into a base preset")
assert(vim.tbl_contains(vscode, "grug-far"), "the vscode preset is missing grug-far")
assert(not vim.tbl_contains(vscode, "telescope"), "the vscode preset must stay a layer-0 set")
assert(config.presets.full.treesitter_parsers == nil, "full should inherit the default parser list")

local unknown, unknown_err = config.resolve_preset("missing")
assert(unknown == nil, "an unknown preset resolved")
assert(unknown_err:find("unknown preset", 1, true) ~= nil, "unknown preset error is unclear: " .. unknown_err)

config.presets.loop_a = { extends = "loop_b" }
config.presets.loop_b = { extends = "loop_a" }
local loop, loop_err = config.resolve_preset("loop_a")
assert(loop == nil and loop_err:find("cycle", 1, true) ~= nil, "preset cycles are not detected")
config.presets.loop_a = nil
config.presets.loop_b = nil

config.presets.child = { extends = "missing_parent" }
local child, child_err = config.resolve_preset("child")
assert(child == nil and child_err:find("unknown preset", 1, true) ~= nil, "broken extends chains are not detected")
config.presets.child = nil

require("vellum").setup({ preset = "bogus", plugins = false })

local state = require("vellum.state")
assert(config.preset == "full", "an unknown preset did not fall back to full")
assert(
    config.preset_warning ~= nil and config.preset_warning:find('unknown preset "bogus"', 1, true) ~= nil,
    "the unknown preset warning is missing"
)
assert(#config.preset_plugins == 29, "preset_plugins was not recorded")
assert(vim.tbl_count(state.plugins) == 29, "state.plugins does not match the fallback preset")
assert(vim.tbl_contains(config.preset_plugins, "dashboard"), "preset_plugins is missing dashboard")

print("vellum preset layers ok")
vim.cmd("qa!")
