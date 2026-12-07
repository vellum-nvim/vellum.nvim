return {
    requires = { "lsp" },
    enabled_plugins = { "typst-preview" },
    lsp = {
        tinymist = {
            enabled = true,
            setup = {
                settings = {
                    formatterMode = "typstyle",
                    formatterPrintWidth = 120,
                    formatterProseWrap = true,
                },
            },
        },
    },
    parsers = { "typst" },
}
