local M = {}

---@param opts table
function M.setup(opts)
    require("dashboard").setup(opts)

    if vim.api.nvim_buf_get_name(0) == "" then
        vim.cmd("Dashboard")
    end

    vim.cmd("highlight DashboardFooter cterm=NONE gui=NONE")
end

return M
