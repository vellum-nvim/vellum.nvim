local config = require("vellum.config")
local state = require("vellum.state")

local pattern = "VellumAfter transparent"
if state.plugins.transparent == nil then
    pattern = "VeryLazy"
end

vim.api.nvim_create_autocmd("User", {
    once = true,
    pattern = pattern,
    callback = function()
        if not state.colorscheme then
            state.colorscheme = config.colorscheme

            local cache = vim.fs.joinpath(vim.fn.stdpath("data"), "colorscheme")
            if vim.uv.fs_stat(cache) then
                local file = io.open(cache, "r")
                if file then
                    state.colorscheme = file:read("*a")
                    file:close()
                end
            end
        end

        if not state.colorschemes[state.colorscheme] then
            vim.notify(
                state.colorscheme .. " is not a valid colorscheme; falling back to " .. config.colorscheme,
                vim.log.levels.WARN
            )
            state.colorscheme = config.colorscheme
        end

        require("vellum.plugins.utils").colorscheme(state.colorscheme, false)
    end,
})
