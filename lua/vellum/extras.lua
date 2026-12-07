local config = require("vellum.config")

local M = {}

---@param target string[]
---@param values string[]?
local function append_unique(target, values)
    for _, value in ipairs(values or {}) do
        if not vim.tbl_contains(target, value) then
            target[#target + 1] = value
        end
    end
end

---@param name string
---@param extra table
local function validate(name, extra)
    if type(extra) ~= "table" then
        error(("extra %q must return a table"):format(name), 0)
    end

    for _, field in ipairs({
        "plugins",
        "lsp",
        "parsers",
        "keymaps",
        "groups",
        "requires",
        "enabled_plugins",
        "disabled_plugins",
    }) do
        if extra[field] ~= nil and type(extra[field]) ~= "table" then
            error(("extra %q field %q must be a table"):format(name, field), 0)
        end
    end

    for _, field in ipairs({ "requires", "enabled_plugins", "parsers", "disabled_plugins" }) do
        for _, value in ipairs(extra[field] or {}) do
            if type(value) ~= "string" then
                error(("extra %q field %q must be a list of strings"):format(name, field), 0)
            end
        end
    end
end

--- Registry entries for the built-in extras.
---@return { name: string, description: string? }[]
function M.available()
    local ok, registry = pcall(require, "vellum.extras.registry")
    if not ok or type(registry) ~= "table" then
        return {}
    end
    return registry
end

---@param name string
---@return string|nil
local function module_file(name)
    local relative = "lua/vellum/extras/" .. name:gsub("%.", "/")
    local files = vim.api.nvim_get_runtime_file(relative .. ".lua", false)
    if #files == 0 then
        files = vim.api.nvim_get_runtime_file(relative .. "/init.lua", false)
    end
    return files[1]
end

---@param name string
---@return table|nil
local function load_extra(name)
    local module = "vellum.extras." .. name
    local file = module_file(name)
    local ok, extra = pcall(require, module)
    if not ok then
        if file == nil then
            vim.notify(
                ("vellum: unknown extra %q; run :VellumExtras to list available extras"):format(name),
                vim.log.levels.WARN
            )
            return nil
        end
        error(("extra %q failed to load: %s"):format(name, extra), 0)
    end

    if type(extra) == "function" then
        local called, value = pcall(extra)
        if not called then
            error(("extra %q failed: %s"):format(name, value), 0)
        end
        extra = value
    end

    validate(name, extra)
    return extra
end

--- Resolve and merge the requested extras in order. `requires` dependencies
--- are resolved first, exactly once. User `plugins`, `lsp`, `keymaps`, and
--- `groups` are applied after this, so they win over an extra.
---@param names string[]?
---@return table
function M.resolve(names)
    local result = {
        names = {},
        plugins = {},
        enabled_plugins = {},
        lsp = {},
        parsers = {},
        keymaps = {},
        groups = {},
        disabled_plugins = {},
    }

    local visiting = {}
    local resolved = {}

    local function merge_extra(name, extra)
        result.names[#result.names + 1] = name
        result.plugins = config.merge_plugin_sections(result.plugins, extra.plugins or {})
        result.lsp = config.merge_override(vim.deepcopy(result.lsp), extra.lsp or {})
        result.keymaps = vim.tbl_extend("force", result.keymaps, extra.keymaps or {})
        result.groups = config.merge_override(result.groups, extra.groups or {})
        append_unique(result.parsers, extra.parsers)
        append_unique(result.enabled_plugins, extra.enabled_plugins)
        append_unique(result.disabled_plugins, extra.disabled_plugins)
    end

    local visit
    visit = function(name)
        if resolved[name] then
            return
        end
        if visiting[name] then
            error(("extra requires cycle involving %q"):format(name), 0)
        end

        visiting[name] = true
        local extra = load_extra(name)
        if extra ~= nil then
            for _, dependency in ipairs(extra.requires or {}) do
                visit(dependency)
            end
        end
        visiting[name] = nil
        resolved[name] = true

        if extra ~= nil then
            merge_extra(name, extra)
        end
    end

    for _, name in ipairs(names or {}) do
        if type(name) ~= "string" then
            vim.notify("vellum: extras must be a list of string names", vim.log.levels.WARN)
        else
            visit(name)
        end
    end

    return result
end

---@return string[]
function M.lines()
    local enabled = config.extras or {}
    local enabled_set = {}
    for _, name in ipairs(enabled) do
        enabled_set[name] = true
    end

    local available = M.available()
    local lines = {
        "Vellum Extras",
        ("Enabled (%d)"):format(#enabled),
    }

    if #enabled == 0 then
        lines[#lines + 1] = "  (none)"
    else
        for _, name in ipairs(enabled) do
            lines[#lines + 1] = "  " .. name
        end
    end

    lines[#lines + 1] = ""
    lines[#lines + 1] = ("Available (%d)"):format(#available)
    for _, item in ipairs(available) do
        local marker = enabled_set[item.name] == true and "*" or " "
        lines[#lines + 1] = ("%s %-18s %s"):format(marker, item.name, item.description or "")
    end

    lines[#lines + 1] = ""
    lines[#lines + 1] = "Add names to extras = { ... } in setup() and restart."

    return lines
end

function M.show()
    local lines = M.lines()
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

    local utils = require("vellum.core.utils")
    local win = utils.centered_float({
        buf = buf,
        width = math.min(100, math.max(40, vim.fn.winwidth(0) - 4)),
        height = math.floor(vim.fn.winheight(0) * 0.8),
        title = "Vellum Extras",
    })

    utils.config_window(win, buf)
end

return M
