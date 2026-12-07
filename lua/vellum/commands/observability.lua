--- Read-only observability commands: Info, Config, Lsp, Extras, About, Health.
local float = require("vellum.ui.float")

local M = {}

local registered = false

--- Register the observability command set.
function M.register()
    if registered then
        return
    end
    registered = true

    vim.api.nvim_create_user_command("VellumAbout", function()
        float.show({
            title = "About Vellum",
            width = 80,
            height = math.floor(vim.fn.winheight(0) * 0.3),
            lines = {
                "",
                "A Neovim distribution core on vim.pack, based on IceNvim.",
                "",
                "Url: https://github.com/vellum-nvim/vellum.nvim",
                "Based on: https://github.com/Shaobin-Jiang/IceNvim",
            },
        })
    end, { nargs = 0 })

    vim.api.nvim_create_user_command("VellumHealth", "checkhealth vellum", { nargs = 0 })

    vim.api.nvim_create_user_command("VellumInfo", function()
        require("vellum.ui.info").show()
    end, { nargs = 0 })

    vim.api.nvim_create_user_command("VellumConfig", function()
        require("vellum.ui.config_view").show()
    end, { nargs = 0 })

    vim.api.nvim_create_user_command("VellumLsp", function()
        require("vellum.ui.lsp_info").show()
    end, { nargs = 0 })

    vim.api.nvim_create_user_command("VellumExtras", function()
        require("vellum.extras").show()
    end, { nargs = 0 })
end

return M
