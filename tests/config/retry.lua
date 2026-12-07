local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.forbid_install()

local vellum = require("vellum")

-- A failed setup() must stay retryable.
local failed = pcall(vellum.setup, { treesitter_parsers = "not-a-list" })
support.falsy(failed, "setup() accepted an invalid treesitter_parsers value")

local messages, restore = support.capture_notify()
vellum.setup({ preset = "bogus", plugins = false })
support.wait_for(function()
    return #messages > 0
end, "the preset fallback warning was not scheduled")
restore()

local warning = messages[1].message
support.truthy(tostring(warning):find("unknown preset", 1, true) ~= nil, "the fallback warns about nothing")
support.truthy(tostring(warning):find("falling back to full", 1, true) ~= nil, "the fallback message is unclear")

local config = require("vellum.config")
local state = require("vellum.state")
support.eq(config.preset, "full", "an unknown preset falls back to full")
support.eq(#config.preset_plugins, 29, "preset_plugins records the fallback")
support.eq(vim.tbl_count(state.plugins), 29, "the fallback preset was not built")

support.finish("config/retry")
