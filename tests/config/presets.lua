local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local config = require("vellum.config")

local expected = {
    minimal = 17,
    balanced = 29,
    full = 29,
    vscode = 4,
}
for name, count in pairs(expected) do
    local plugins, err = config.resolve_preset(name)
    support.truthy(plugins ~= nil, err)
    support.eq(#plugins, count, ("preset %s plugin count"):format(name))
end

local minimal = config.resolve_preset("minimal")
local balanced = config.resolve_preset("balanced")
local vscode = config.resolve_preset("vscode")
support.contains(minimal, "telescope", "minimal contains telescope")
support.contains(balanced, "dashboard", "balanced extends minimal")
support.falsy(vim.tbl_contains(minimal, "dashboard"), "minimal does not contain dashboard")
support.falsy(vim.tbl_contains(balanced, "blink-cmp"), "base presets do not bake in LSP plugins")
support.contains(vscode, "grug-far", "vscode contains grug-far")
support.falsy(vim.tbl_contains(vscode, "telescope"), "vscode stays a layer-0 set")

local unknown, unknown_err = config.resolve_preset("missing")
support.falsy(unknown, "an unknown preset resolves to nil")
support.truthy(tostring(unknown_err):find("unknown preset", 1, true) ~= nil, "unknown preset reports a clear error")

config.presets.loop_a = { extends = "loop_b" }
config.presets.loop_b = { extends = "loop_a" }
local loop, loop_err = config.resolve_preset("loop_a")
support.falsy(loop, "a preset cycle resolves to nil")
support.truthy(tostring(loop_err):find("cycle", 1, true) ~= nil, "a preset cycle is reported")
config.presets.loop_a = nil
config.presets.loop_b = nil

config.presets.child = { extends = "missing_parent" }
local child, child_err = config.resolve_preset("child")
support.falsy(child, "a broken extends chain resolves to nil")
support.truthy(tostring(child_err):find("unknown preset", 1, true) ~= nil, "a broken extends chain is reported")
config.presets.child = nil

local invalid, invalid_err = config.resolve_preset(42)
support.falsy(invalid, "a non-string preset resolves to nil")
support.truthy(tostring(invalid_err):find("preset must be a name", 1, true) ~= nil, "non-string presets are rejected")

support.finish("config/presets")
