local M = {}

--- Load the core subset the VS Code profile needs: common options, the
--- observability commands, FileType defaults, and keymaps.
function M.load()
    local state = require("vellum.state")

    require("vellum.core.options")
    require("vellum.commands.observability").register()

    state.ft = require("vellum.core.ft").defaults
    state.keymap = require("vellum.core.keymap")
end

return M
