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
        plugins_state = {},
        dependencies = {},
        errors = {},
        startup_time = nil,
    },
    startup_time = nil,
    undotree_buffer = nil,
    telescope_split = nil,
    transparent_augroup = nil,
    transparent_autocmd = nil,
}

return state
