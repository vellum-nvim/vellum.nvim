return {
    requires = { "lsp" },
    lsp = {
        pyright = {
            enabled = true,
            formatter = { "ruff", "ruff_format" },
            setup = {
                settings = {
                    pyright = { disableTaggedHints = false },
                    python = {
                        analysis = {
                            autoSearchPaths = true,
                            useLibraryCodeForTypes = true,
                            diagnosticMode = "openFilesOnly",
                            typeCheckingMode = "basic",
                        },
                    },
                },
                on_attach = function(client, bufnr)
                    local candidates = { require("vellum.core.utils").get_root() }
                    local level = 0
                    for dir in vim.fs.parents(vim.api.nvim_buf_get_name(bufnr)) do
                        candidates[#candidates + 1] = dir
                        level = level + 1
                        if level >= 3 then
                            break
                        end
                    end
                    for _, candidate in ipairs(candidates) do
                        local venv_pythons = { vim.fs.joinpath(candidate, ".venv", "bin", "python3") }
                        if require("vellum.core.utils").is_windows then
                            table.insert(venv_pythons, 1, vim.fs.joinpath(candidate, ".venv", "Scripts", "python.exe"))
                        end
                        for _, python in ipairs(venv_pythons) do
                            if vim.uv.fs_stat(python) then
                                client.settings.python = vim.tbl_deep_extend(
                                    "force",
                                    client.settings.python --[[@as table]],
                                    { pythonPath = python }
                                )
                                return
                            end
                        end
                    end
                end,
            },
        },
    },
    parsers = { "python" },
}
