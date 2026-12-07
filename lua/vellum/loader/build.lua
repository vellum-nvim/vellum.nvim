--- Build steps for plugin sections: run a section's build command or function
--- and resolve the installed path of its pack.
local utils = require("vellum.core.utils")

local M = {}

--- Find the installed path of a `vim.pack` plugin by pack name.
---@param pack_name string
---@return string|nil
function M.installed_path(pack_name)
    local ok, plugins = pcall(vim.pack.get)
    if not ok then
        return nil
    end
    for _, plugin in ipairs(plugins) do
        if plugin.spec.name == pack_name then
            return plugin.path
        end
    end
    return nil
end

--- Run a section's build step.
--- Builds run after a plugin is installed or updated and on demand through
--- `:VellumBuild`.
---@param section string
---@param plugin table
---@param path string
---@return boolean ok
---@return string|nil err
function M.run(section, plugin, path)
    local build = plugin.build
    if build == nil then
        return false, ("%s has no build step"):format(section)
    end

    vim.notify(("Vellum: running build for %s"):format(section), vim.log.levels.INFO)

    if type(build) == "string" then
        if vim.startswith(build, ":") then
            local ok, err = pcall(vim.cmd, build)
            if not ok then
                return false, ("build failed for %s: %s"):format(section, err)
            end
            return true
        end

        local shell = utils.is_windows and { "cmd", "/c", build } or { "bash", "-c", build }
        vim.system(shell, { cwd = path, text = true }, function(out)
            if out.code == 0 then
                return
            end
            vim.schedule(function()
                local detail = vim.trim(out.stderr or "")
                if detail == "" then
                    detail = ("exit code %d"):format(out.code)
                end
                vim.notify(("Vellum: build failed for %s: %s"):format(section, detail), vim.log.levels.WARN)
            end)
        end)
        return true
    end

    local ok, err = pcall(build)
    if not ok then
        return false, ("build failed for %s: %s"):format(section, err)
    end
    return true
end

return M
