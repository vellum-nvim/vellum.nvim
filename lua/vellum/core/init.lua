local M = {}

function M.load()
    local state = require("vellum.state")

    require("vellum.core.shell").sync_env()
    require("vellum.core.basic")
    require("vellum.core.ui")
    require("vellum.core.commands")
    require("vellum.core.terminal")

    state.ft = require("vellum.core.ft").defaults
    state.keymap = require("vellum.core.keymap")

    require("vellum.core.miscellaneous")
end

return M
