local M = {}

function M.build()
    return vim.tbl_extend(
        "force",
        require("vellum.lsp.plugins"),
        require("vellum.lsp.completion"),
        require("vellum.lsp.format"),
        require("vellum.lsp.extra")
    )
end

return M
