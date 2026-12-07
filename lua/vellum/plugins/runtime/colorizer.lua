local M = {}

---@param opts table
function M.setup(opts)
    require("colorizer").setup(opts)
    vim.cmd("ColorizerToggle")
end

return M
