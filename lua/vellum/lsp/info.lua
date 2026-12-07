local config = require("vellum.config")
local state = require("vellum.state")
local utils = require("vellum.core.utils")

local M = {}

---@param spec table
---@return string[]
local function formatters(spec)
    local value = spec.formatter
    if type(value) == "string" then
        return { value }
    end
    if type(value) == "table" then
        return value
    end
    return {}
end

---@return table|nil
local function mason_registry()
    local ok, registry = pcall(require, "mason-registry")
    if not ok then
        return nil
    end
    return registry
end

---@param registry table
---@param name string
---@return boolean|nil
local function is_installed(registry, name)
    local package = config.mason_aliases[name] or name
    local ok, handle = pcall(registry.get_package, package)
    if not ok then
        return nil
    end
    local installed_ok, installed = pcall(handle.is_installed, handle)
    return installed_ok and installed or nil
end

---@return string[]
function M.lines()
    local enabled = {}
    local disabled = {}
    for name, spec in pairs(state.lsp) do
        if type(spec) == "table" and spec.enabled == true then
            enabled[#enabled + 1] = name
        else
            disabled[#disabled + 1] = name
        end
    end
    table.sort(enabled)
    table.sort(disabled)

    local registry = mason_registry()
    local lines = {
        "Vellum LSP",
        ("Neovim %s · %d enabled · %d available"):format(utils.version, #enabled, #disabled),
        "",
        ("Enabled (%d)"):format(#enabled),
    }

    for _, name in ipairs(enabled) do
        local spec = state.lsp[name]
        local formatter_list = formatters(spec)
        local formatter = #formatter_list > 0 and table.concat(formatter_list, ", ") or "-"
        local status
        if spec.managed_by_plugin == true then
            status = "managed by plugin"
        elseif registry == nil then
            status = "Mason not loaded"
        else
            local installed = is_installed(registry, name)
            status = installed == true and "installed" or (installed == false and "not installed" or "unknown")
        end
        lines[#lines + 1] = ("  %-28s %-28s %s"):format(name, formatter, status)
    end

    if #enabled == 0 then
        lines[#lines + 1] = "  (none)"
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Enable a language extra, or add a custom entry to the `lsp` table passed to setup()."
    end

    lines[#lines + 1] = ""
    lines[#lines + 1] = ("Available (%d)"):format(#disabled)
    for _, name in ipairs(disabled) do
        local spec = state.lsp[name]
        local formatter_list = formatters(spec)
        local formatter = #formatter_list > 0 and table.concat(formatter_list, ", ") or "-"
        lines[#lines + 1] = ("  %-28s %s"):format(name, formatter)
    end

    lines[#lines + 1] = ""
    lines[#lines + 1] =
        "Enable a language extra (it requires the `lsp` extra) and restart; Mason installs enabled servers."

    return lines
end

function M.show()
    local lines = M.lines()
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

    local win = utils.centered_float({
        buf = buf,
        width = math.min(100, math.max(40, vim.fn.winwidth(0) - 4)),
        height = math.floor(vim.fn.winheight(0) * 0.8),
        title = "Vellum LSP",
    })

    utils.config_window(win, buf)
end

return M
