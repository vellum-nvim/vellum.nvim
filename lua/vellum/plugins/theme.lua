--- Startup theme handling and the single colorscheme apply path.
local config = require("vellum.config")
local state = require("vellum.state")

local M = {}

---@return string
local function cache_path()
    return vim.fs.joinpath(vim.fn.stdpath("data"), "colorscheme")
end

--- The colorscheme cached by the last explicit selection, if any.
---@return string|nil
function M.cached()
    local path = cache_path()
    if not vim.uv.fs_stat(path) then
        return nil
    end

    local file = io.open(path, "r")
    if file == nil then
        return nil
    end
    local name = file:read("*a")
    file:close()
    name = vim.trim(name or "")
    if name == "" then
        return nil
    end
    return name
end

--- Cache an explicit colorscheme selection.
---@param name string
function M.cache(name)
    local file = io.open(cache_path(), "w")
    if file == nil then
        return
    end
    file:write(name)
    file:close()
end

--- Apply a colorscheme variant by its stable id.
---@param name string
---@param transparent boolean?
---@return boolean ok
function M.apply(name, transparent)
    state.colorscheme = name

    local colorscheme = state.colorschemes[name]
    if not colorscheme then
        vim.notify(name .. " is not a valid colorscheme!", vim.log.levels.ERROR)
        return false
    end

    -- Colorscheme plugins are lazy sections: load the section's pack only, not
    -- its config, and record the colorscheme trigger for the profile.
    local section = state.colorscheme_plugins[colorscheme.name]
    if section ~= nil then
        local loaded = require("vellum.loader").packadd(section)
        if loaded and state.profile.plugins_trigger[section] == nil then
            state.profile.plugins_trigger[section] = { type = "colorscheme" }
        end
    end

    if type(colorscheme.setup) == "table" then
        require(colorscheme.name).setup(colorscheme.setup)
    elseif type(colorscheme.setup) == "function" then
        colorscheme.setup()
    end

    vim.cmd("colorscheme " .. colorscheme.name)
    vim.o.background = colorscheme.background

    vim.api.nvim_set_hl(0, "Visual", { reverse = true })

    vim.api.nvim_exec_autocmds("User", { pattern = "VellumAfter colorscheme" })

    if transparent ~= false and state.plugins["transparent"] ~= nil then
        if colorscheme.transparent then
            pcall(vim.cmd, "TransparentEnable")
        else
            pcall(vim.cmd, "TransparentDisable")
        end
    end

    return true
end

--- Wait for the earliest safe startup event and apply the startup colorscheme.
function M.start()
    local pattern = "VeryLazy"
    if state.plugins.transparent ~= nil then
        pattern = "VellumAfter transparent"
    end

    vim.api.nvim_create_autocmd("User", {
        once = true,
        pattern = pattern,
        callback = function()
            local name = state.colorscheme or M.cached() or config.colorscheme
            if not state.colorschemes[name] then
                vim.notify(
                    name .. " is not a valid colorscheme; falling back to " .. config.colorscheme,
                    vim.log.levels.WARN
                )
                name = config.colorscheme
            end

            M.apply(name, false)
        end,
    })
end

return M
