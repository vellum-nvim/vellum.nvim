return {
    requires = { "lsp" },
    enabled_plugins = { "rustaceanvim" },
    lsp = {
        rust = {
            enabled = true,
            managed_by_plugin = true,
        },
    },
    parsers = { "rust" },
}
