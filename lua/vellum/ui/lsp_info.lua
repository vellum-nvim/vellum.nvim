local float = require("vellum.ui.float")
local state = require("vellum.state")
local util = require("vellum.lsp.util")
local utils = require("vellum.core.utils")

local M = {}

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
    local package = util.package_name(name)
    local ok, handle = pcall(registry.get_package, package)
    if not ok then
        return nil
    end
    local installed_ok, installed = pcall(handle.is_installed, handle)
    return installed_ok and installed or nil
end

---@return string[]
function M.lines()
    local enabled = util.enabled_servers(state.lsp)
    local enabled_set = {}
    for _, name in ipairs(enabled) do
        enabled_set[name] = true
    end

    local disabled = {}
    for _, name in ipairs(util.servers(state.lsp)) do
        if not enabled_set[name] then
            disabled[#disabled + 1] = name
        end
    end

    local registry = mason_registry()
    local lines = {
        "Vellum LSP",
        ("Neovim %s · %d enabled · %d available"):format(utils.version, #enabled, #disabled),
        "",
        ("Enabled (%d)"):format(#enabled),
    }

    for _, name in ipairs(enabled) do
        local spec = state.lsp[name]
        local formatter_list = util.formatters(spec)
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
        local formatter_list = util.formatters(spec)
        local formatter = #formatter_list > 0 and table.concat(formatter_list, ", ") or "-"
        lines[#lines + 1] = ("  %-28s %s"):format(name, formatter)
    end

    lines[#lines + 1] = ""
    lines[#lines + 1] =
        "Enable a language extra (it requires the `lsp` extra) and restart; Mason installs enabled servers."

    return lines
end

--- Open the LSP window.
---@return integer buf
---@return integer win
function M.show()
    return float.show({ title = "Vellum LSP", lines = M.lines(), height = math.floor(vim.fn.winheight(0) * 0.8) })
end

return M
