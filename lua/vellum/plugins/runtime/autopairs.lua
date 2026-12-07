local M = {}

---@param opts table
function M.setup(opts)
    local npairs = require("nvim-autopairs")
    npairs.setup(opts)

    local Rule = require("nvim-autopairs.rule")
    npairs.add_rule(Rule("<", ">", {
        "lua",
        "c",
        "cpp",
        "typescript",
        "rust",
    }):with_pair(function(event)
        local prev = event.line:sub(event.col - 1, event.col - 1)
        return prev:match("[%w_:)'\"]") ~= nil
    end))
end

return M
