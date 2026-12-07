return {
    requires = { "lsp" },
    enabled_plugins = { "flutter-tools" },
    lsp = {
        flutter = {
            enabled = true,
            managed_by_plugin = true,
        },
    },
    parsers = { "dart" },
}
