local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.prepend_fixtures()
support.forbid_install()

local messages, restore = support.capture_notify()

require("vellum").setup({
    extras = { "lang.demo_enabled" },
    plugins = false,
})

support.wait_for(function()
    for _, message in ipairs(messages) do
        if message.message:find("unknown plugin", 1, true) then
            return true
        end
    end
    return false
end, "the unknown enabled_plugins warning was not scheduled")

local config = require("vellum.config")
local state = require("vellum.state")

support.truthy(state.plugins.fidget ~= nil, "enabled_plugins did not include fidget")
support.truthy(state.plugins.demo_extra ~= nil, "a new extra section is not enabled automatically")
support.truthy(state.plugins.demo_disabled ~= nil, "a second new extra section is missing")
support.eq(state.plugins.telescope.opts.extra, true, "an existing section did not merge the extra opts")
support.eq(state.plugins["grug-far"].opts.extra, true, "a second existing section did not merge the extra opts")
support.truthy(config.extra_enabled_plugins ~= nil, "enabled_plugins was not recorded")

local before = #messages
require("vellum").setup({ plugins = false })
restore()
support.truthy(#messages > before, "a second setup() did not warn")
support.truthy(
    tostring(messages[#messages].message):find("already run", 1, true) ~= nil,
    "the idempotence warning is unclear"
)

support.finish("extras/enabled_plugins")
