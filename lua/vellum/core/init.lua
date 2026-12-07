--- Load the editor baseline: shell environment, options, UI, FileType defaults,
--- keymaps, clipboard, working directory, shada, and the core command sets.
local M = {}

--- Load the full Neovim core.
function M.load()
    local state = require("vellum.state")

    require("vellum.core.shell").sync_env()
    require("vellum.core.options")
    require("vellum.core.ui")
    require("vellum.core.shada")
    require("vellum.core.clipboard")
    require("vellum.core.chdir")

    state.ft = require("vellum.core.ft").defaults
    state.keymap = require("vellum.core.keymap")

    require("vellum.commands.observability").register()
    require("vellum.commands.terminal").register()
    require("vellum.commands.misc").register()
end

return M
