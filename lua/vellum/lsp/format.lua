local state = require("vellum.state")

return {
    ["null-ls"] = {
        "nvimtools/none-ls.nvim",
        dependencies = { "nvim-lua/plenary.nvim", "nvimtools/none-ls-extras.nvim" },
        event = "VellumLoad",
        opts = {
            debug = false,
        },
        config = function(opts)
            local null_ls = require("null-ls")
            local builtins = require("null-ls.builtins._meta.formatting")

            local sources = {}
            local server_names = vim.tbl_keys(state.lsp)
            table.sort(server_names)
            for _, name in ipairs(server_names) do
                local config = state.lsp[name]
                if type(config) == "table" and config.enabled == true then
                    local formatters = config.formatter
                    if type(formatters) == "string" then
                        formatters = { formatters }
                    end
                    for _, formatter in ipairs(formatters or {}) do
                        local base
                        if builtins[formatter] ~= nil then
                            base = "null-ls.builtins.formatting."
                        else
                            base = "none-ls.formatting."
                        end
                        local ok, source = pcall(require, base .. formatter)
                        if ok and source then
                            sources[#sources + 1] = source
                        elseif not ok then
                            vim.notify(
                                ("vellum: could not load formatter %q for %s: %s"):format(formatter, name, source),
                                vim.log.levels.WARN
                            )
                        end
                    end
                end
            end

            null_ls.setup(vim.tbl_deep_extend("keep", opts, { sources = sources }))
            vim.lsp.config("null-ls", {})
        end,
        keys = {
            {
                "<leader>lf",
                function()
                    local active_client = vim.lsp.get_clients({ bufnr = 0, name = "null-ls" })

                    local format_option = { async = true }
                    if #active_client > 0 then
                        format_option.name = "null-ls"
                    end
                    vim.lsp.buf.format(format_option)
                end,
                mode = { "n", "v" },
                desc = "format code",
            },
        },
    },
}
