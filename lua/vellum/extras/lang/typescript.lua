return {
    requires = { "lsp" },
    lsp = {
        ["typescript-language-server"] = {
            enabled = true,
            formatter = "prettier",
            setup = {
                root_dir = function(_, on_dir)
                    on_dir(require("vellum.core.utils").get_root())
                end,
                on_attach = function(client)
                    if #vim.lsp.get_clients({ name = "denols" }) > 0 then
                        client.stop()
                    end
                end,
            },
        },
    },
    parsers = { "typescript", "tsx", "javascript" },
}
