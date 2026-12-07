return {
    requires = { "lsp" },
    lsp = {
        gopls = {
            enabled = true,
            formatter = "gofumpt",
            setup = {
                settings = {
                    gopls = {
                        analyses = {
                            unusedparams = true,
                        },
                    },
                },
            },
        },
    },
    parsers = { "go" },
}
