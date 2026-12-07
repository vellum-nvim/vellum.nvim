return {
    requires = { "lsp" },
    lsp = {
        ["html-lsp"] = {
            enabled = true,
            formatter = "prettier",
        },
        ["css-lsp"] = {
            enabled = true,
            formatter = "prettier",
            setup = {
                settings = {
                    css = {
                        validate = true,
                        lint = {
                            unknownAtRules = "ignore",
                        },
                    },
                    less = {
                        validate = true,
                        lint = {
                            unknownAtRules = "ignore",
                        },
                    },
                    scss = {
                        validate = true,
                        lint = {
                            unknownAtRules = "ignore",
                        },
                    },
                },
            },
        },
        ["emmet-ls"] = {
            enabled = true,
            setup = {
                filetypes = { "html", "typescriptreact", "javascriptreact", "css", "sass", "scss", "less" },
            },
        },
        ["json-lsp"] = {
            enabled = false,
            formatter = "prettier",
        },
    },
    parsers = { "html", "css", "javascript", "typescript", "tsx" },
}
