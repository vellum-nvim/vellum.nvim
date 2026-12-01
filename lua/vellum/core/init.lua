local M = {}

function M.load()
    local state = require("vellum.state")
    local utils = require("vellum.core.utils")

    if not utils.is_vscode then
        require("vellum.core.shell").sync_env()
    end

    require("vellum.core.basic")
    require("vellum.core.commands")
    require("vellum.core.terminal")

    state.ft = require("vellum.core.ft").defaults
    state.keymap = require("vellum.core.keymap")

    require("vellum.core.miscellaneous")
end

return M
