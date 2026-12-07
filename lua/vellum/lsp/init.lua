local M = {}

--- The plugin section tables owned by the LSP pipeline.
--- Server registrations are not here: they live in `vellum.extras.lang.*`.
---@return table<string, table>
function M.build()
    local sections = {
        mason = require("vellum.lsp.mason").build(),
    }

    for _, module in ipairs({
        require("vellum.lsp.completion"),
        require("vellum.lsp.format"),
        require("vellum.lsp.extra"),
    }) do
        for name, section in pairs(module) do
            sections[name] = section
        end
    end

    return sections
end

return M
