return {
    requires = { "lsp" },
    lsp = {
        texlab = {
            enabled = true,
            formatter = "tex_fmt",
            setup = {},
        },
    },
    parsers = { "latex", "bibtex" },
}
