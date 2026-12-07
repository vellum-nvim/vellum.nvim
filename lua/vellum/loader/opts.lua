local config = require("vellum.config")
local merge = require("vellum.config.merge")

local M = {}

--- Resolve the default opts of a merged section.
--- Default opts may be a table or a function; functions run when the plugin
--- loads so they can require that plugin's own modules.
---@param section table
---@return table
local function default_opts(section)
    local value = section._default_opts
    if type(value) == "function" then
        local result = value()
        return type(result) == "table" and result or {}
    end
    if type(value) == "table" then
        return vim.deepcopy(value)
    end
    return {}
end

--- Resolve a plugin section's `opts` at load time.
--- A table deep-merges into the default opts; a function receives
--- `(defaults, config)` and may return the final table. Arrays are replaced,
--- matching the rest of Vellum's merge model.
---@param section table
---@return table
function M.resolve(section)
    local defaults = default_opts(section)
    local opts = section.opts

    if opts == false then
        return {}
    end

    if type(opts) == "function" then
        local ok, result = pcall(opts, defaults, config)
        if not ok then
            error(("opts function failed: %s"):format(result), 0)
        end
        if type(result) == "table" then
            return result
        end
        return defaults
    end

    if type(opts) == "table" then
        if section._default_opts ~= nil then
            return merge.merge_override(defaults, vim.deepcopy(opts))
        end
        return opts
    end

    return defaults
end

return M
