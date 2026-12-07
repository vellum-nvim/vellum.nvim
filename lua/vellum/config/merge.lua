--- Pure merge primitives for the Vellum configuration.
--- This module has no runtime state and must not load plugins or commands.
local M = {}

---@param value any
---@return boolean
function M.is_array(value)
    if type(value) ~= "table" then
        return false
    end

    local max = 0
    for key in pairs(value) do
        if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then
            return false
        end
        if key > max then
            max = key
        end
    end

    return max > 0 and max == #value
end

---@param target string[]
---@param values string[]?
function M.append_unique(target, values)
    for _, value in ipairs(values or {}) do
        if not vim.tbl_contains(target, value) then
            target[#target + 1] = value
        end
    end
end

--- Merge two tables recursively. Nested maps merge, arrays replace.
---@param base table
---@param override table
---@return table
function M.merge_override(base, override)
    for key, value in pairs(override) do
        if
            type(value) == "table"
            and type(base[key]) == "table"
            and not M.is_array(value)
            and not M.is_array(base[key])
        then
            M.merge_override(base[key], value)
        else
            base[key] = value
        end
    end

    return base
end

--- Merge user plugin sections into the default plugin table.
--- A same-named section keeps its default fields and deep-merges `opts`; set
--- `replace = true` on the user section to replace the default section whole.
---@param defaults table<string, table>
---@param user table<string, table>?
---@return table<string, table>
function M.merge_plugin_sections(defaults, user)
    local result = vim.deepcopy(defaults)

    for name, section in pairs(user or {}) do
        if type(section) ~= "table" then
            error(("plugins[%q] must be a table"):format(name), 0)
        end

        local default = defaults[name]
        if default == nil or section.replace == true then
            local replacement = vim.deepcopy(section)
            replacement.replace = nil
            result[name] = replacement
        else
            local merged = vim.deepcopy(default)
            for key, value in pairs(section) do
                if key ~= "opts" and key ~= "replace" then
                    merged[key] = vim.deepcopy(value)
                end
            end

            local user_opts = section.opts
            if user_opts == false then
                merged.opts = false
                merged._default_opts = nil
            elseif user_opts ~= nil then
                if type(user_opts) == "table" and type(default.opts) == "table" then
                    merged.opts = M.merge_override(vim.deepcopy(default.opts), vim.deepcopy(user_opts))
                else
                    merged.opts = vim.deepcopy(user_opts)
                    if default.opts ~= nil then
                        merged._default_opts = vim.deepcopy(default.opts)
                    end
                end
            end

            result[name] = merged
        end
    end

    return result
end

--- Resolve a preset and its `extends` chain into the plugin names it enables.
--- A preset without `extends` starts from an empty set, so a preset can define
--- a layer-0 set such as `vscode`.
---@param presets table<string, table>
---@param name string
---@return string[]|nil plugins
---@return string|nil err
function M.resolve_preset(presets, name)
    if type(name) ~= "string" then
        return nil, ("preset must be a name, got %s"):format(type(name))
    end

    local plugins = {}
    local seen = {}
    local current = name

    while current ~= nil do
        if seen[current] then
            return nil, ("preset %q has a cycle"):format(name)
        end
        seen[current] = true

        local preset = presets[current]
        if type(preset) ~= "table" then
            if current == name then
                return nil, ("unknown preset %q"):format(name)
            end
            return nil, ("preset %q extends unknown preset %q"):format(name, current)
        end
        if preset.plugins ~= nil and type(preset.plugins) ~= "table" then
            return nil, ("preset %q plugins must be a list"):format(current)
        end
        if preset.extends ~= nil and type(preset.extends) ~= "string" then
            return nil, ("preset %q extends must be a preset name"):format(current)
        end

        M.append_unique(plugins, preset.plugins)
        current = preset.extends
    end

    table.sort(plugins)
    return plugins
end

return M
