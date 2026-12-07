local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.prepend_fixtures()

local extras = require("vellum.extras")
support.eq(package.loaded["vellum.config"], nil, "extras pulled in the composed config at require time")

-- `requires` resolves depth-first and exactly once.
local resolved = extras.resolve({ "lang.requires_a", "lang.demo" })
support.eq(package.loaded["vellum.config"], nil, "the extras resolver pulled in the composed config")
support.eq(resolved.names, { "lang.demo", "lang.requires_a" }, "requires order or de-duplication is wrong")
support.contains(resolved.parsers, "zig", "the required extra's parsers are missing")
support.contains(resolved.parsers, "alpha", "the requiring extra's parsers are missing")
support.truthy(resolved.plugins.demo ~= nil, "the required extra's plugin section is missing")

local missing_dependency = extras.resolve({ "lang.requires_missing" })
support.eq(missing_dependency.names, { "lang.requires_missing" }, "a missing dependency name was recorded")
support.contains(missing_dependency.parsers, "beta", "the extra still applies after a missing dependency")

local unknown = extras.resolve({ "lang.missing" })
support.eq(unknown.names, {}, "an unknown extra should be skipped")

support.expect_error(function()
    extras.resolve({ "lang.broken" })
end, "failed to load", "a broken extra must raise instead of looking unknown")

support.expect_error(function()
    extras.resolve({ "lang.cycle_a" })
end, "cycle", "an extra requires cycle must be reported")

local messages, restore = support.capture_notify()
local invalid = extras.resolve({ 42 })
support.wait_for(function()
    return #messages > 0
end, "the non-string extra warning was not scheduled")
restore()
support.eq(invalid.names, {}, "a non-string extra name should be skipped")
support.truthy(tostring(messages[1].message):find("list of string names", 1, true) ~= nil, "unclear non-string warning")

support.finish("extras/requires")
