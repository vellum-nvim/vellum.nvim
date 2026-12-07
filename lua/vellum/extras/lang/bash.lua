return {
    requires = { "lsp" },
    lsp = {
        ["bash-language-server"] = {
            enabled = true,
            formatter = "shfmt",
        },
    },
}
