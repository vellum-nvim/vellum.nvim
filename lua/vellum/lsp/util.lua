--- Normalization helpers for LSP registrations.
--- Everything that reads the enabled/formatter/Mason-alias shape of an LSP
--- entry goes through this module.
local config = require("vellum.config")
local state = require("vellum.state")

local M = {}

---@param lsp table<string, table>?
---@return table<string, table>
local function registrations(lsp)
    return lsp or state.lsp
end

--- Every registration name, sorted.
---@param lsp table<string, table>?
---@return string[]
function M.servers(lsp)
    local names = vim.tbl_keys(registrations(lsp))
    table.sort(names)
    return names
end

--- Names of registrations with `enabled = true`, sorted.
---@param lsp table<string, table>?
---@return string[]
function M.enabled_servers(lsp)
    local names = {}
    for name, spec in pairs(registrations(lsp)) do
        if type(spec) == "table" and spec.enabled == true then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    return names
end

--- The formatter list of one registration as an array.
---@param spec table?
---@return string[]
function M.formatters(spec)
    local value = spec and spec.formatter
    if type(value) == "string" then
        return { value }
    end
    if type(value) == "table" then
        return value
    end
    return {}
end

--- Resolve an LSP or formatter name to its Mason package name.
---@param name string
---@param aliases table<string, string>?
---@return string
function M.package_name(name, aliases)
    return (aliases or config.mason_aliases)[name] or name
end

--- Mason packages required by enabled registrations and their formatters.
---@param lsp table<string, table>?
---@return table<string, boolean>
function M.packages(lsp)
    local packages = {}
    local all = registrations(lsp)
    for _, name in ipairs(M.enabled_servers(all)) do
        packages[M.package_name(name)] = true
        for _, formatter in ipairs(M.formatters(all[name])) do
            packages[M.package_name(formatter)] = true
        end
    end
    return packages
end

return M
