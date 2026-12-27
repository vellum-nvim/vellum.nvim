local config = require("vellum.config")
local float = require("vellum.ui.float")
local loader = require("vellum.loader")
local lsp_util = require("vellum.lsp.util")
local state = require("vellum.state")
local utils = require("vellum.core.utils")
local version = require("vellum.version")

local M = {}

---@return string[]
function M.enabled_lsp_servers()
    return lsp_util.enabled_servers(state.lsp)
end

---@param value string|nil
---@param fallback string
---@return string
local function or_fallback(value, fallback)
    if value == nil or value == "" then
        return fallback
    end
    return value
end

---@return string[]
function M.lines()
    local counts = loader.counts()
    local root = version.root()
    local pack_name = version.pack_name()
    local lockfile = vim.fs.joinpath(vim.fn.stdpath("config"), "nvim-pack-lock.json")
    if vim.fn.exists("+packlockfile") == 1 then
        lockfile = vim.o.packlockfile
    end
    local lsp_servers = M.enabled_lsp_servers()

    local startup = "n/a"
    if state.profile.startup_time ~= nil then
        startup = tostring(math.floor(state.profile.startup_time / 1e4 + 0.5) / 100) .. " ms"
    end

    local platforms = {}
    if utils.is_windows then
        platforms[#platforms + 1] = "Windows"
    elseif utils.is_mac then
        platforms[#platforms + 1] = "macOS"
    elseif utils.is_linux then
        platforms[#platforms + 1] = "Linux"
    end
    if utils.is_wsl then
        platforms[#platforms + 1] = "WSL"
    end
    if utils.is_neovide then
        platforms[#platforms + 1] = "Neovide"
    end

    local plugins_managed = next(state.profile.plugins) ~= nil
    local plugin_line = ("Plugins      %d total, %d enabled, %d loaded, %d failed"):format(
        counts.total,
        counts.enabled,
        counts.loaded,
        counts.failed
    )
    if not plugins_managed then
        plugin_line = plugin_line .. " (not managed in this session)"
    end

    local lines = {
        ("Vellum %s (%s)"):format(version.version, version.tag),
        ("Repository   %s"):format(version.repository),
        ("Preset       %s"):format(config.preset),
        ("Extras       %s"):format(#config.extras > 0 and table.concat(config.extras, ", ") or "none"),
        ("Neovim       %s (minimum %s)"):format(utils.version, version.min_neovim),
        ("Platform     %s"):format(or_fallback(table.concat(platforms, ", "), "unknown")),
        ("Config       %s"):format(vim.fn.stdpath("config")),
        ("Vellum       %s"):format(or_fallback(root, "not found on runtimepath")),
        ("Source       %s"):format(
            pack_name and ("vim.pack (" .. pack_name .. ")") or "local checkout (not managed by vim.pack)"
        ),
        ("Data         %s"):format(vim.fn.stdpath("data")),
        ("Lockfile     %s (%s)"):format(lockfile, vim.uv.fs_stat(lockfile) and "present" or "missing"),
        plugin_line,
        ("LSP          %d enabled%s"):format(
            #lsp_servers,
            #lsp_servers > 0 and (": " .. table.concat(lsp_servers, ", ")) or ""
        ),
        ("Parsers      %d configured"):format(#(config.treesitter_parsers or {})),
        ("Startup      %s"):format(startup),
    }

    if counts.failed > 0 then
        local failed = vim.tbl_keys(state.profile.errors)
        table.sort(failed)
        lines[#lines + 1] = "Failed       " .. table.concat(failed, ", ")
        lines[#lines + 1] = "Run :VellumCheck for details."
    end

    return lines
end

--- Open the information window.
---@return integer buf
---@return integer win
function M.show()
    return float.show({ title = "Vellum Info", lines = M.lines() })
end

return M
