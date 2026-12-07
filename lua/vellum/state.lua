--- Runtime state shared across layers.
--- Only data that more than one module reads belongs here; feature-local
--- state stays in the module that owns it.
local state = {
    symbols = {},
    keymap = {},
    ft = {},
    plugins = {},
    lsp = {},
    colorschemes = {},
    colorscheme_plugins = {},
    colorscheme = nil,
    profile = {
        plugins = {},
        plugins_trigger = {},
        dependencies = {},
        errors = {},
        startup_time = nil,
    },
}

return state
