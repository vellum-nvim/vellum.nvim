local ft = require("vellum.core.ft")

local M = {}

---@param opts table
function M.setup(opts)
    require("neogit").setup(opts)
    ft.set("NeogitCommitMessage", function()
        vim.api.nvim_win_set_cursor(0, { 1, 0 })
    end)
    ft.set("Neogit*", function()
        vim.wo.colorcolumn = ""
    end)
end

return M
