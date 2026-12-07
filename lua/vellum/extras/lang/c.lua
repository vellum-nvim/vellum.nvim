return {
    requires = { "lsp" },
    lsp = {
        clangd = {
            enabled = true,
        },
    },
    parsers = { "c", "cpp" },
}
