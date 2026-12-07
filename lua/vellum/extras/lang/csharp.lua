return {
    requires = { "lsp" },
    lsp = {
        omnisharp = {
            enabled = true,
            formatter = "csharpier",
            setup = {
                cmd = {
                    "dotnet",
                    vim.fs.joinpath(vim.fn.stdpath("data"), "mason/packages/omnisharp/libexec/Omnisharp.dll"),
                },
                on_attach = function(client, _)
                    client.server_capabilities.semanticTokensProvider = nil
                end,
            },
        },
    },
    parsers = { "c_sharp" },
}
