local M = {}

function M.load()
    local state = require("vellum.state")

    require("vellum.core.basic")
    require("vellum.core.commands")

    state.ft = require("vellum.core.ft").defaults
    state.keymap = require("vellum.core.keymap")
end

return M
