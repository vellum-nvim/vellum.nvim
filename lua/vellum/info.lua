local config = require("vellum.config")
local state = require("vellum.state")
local utils = require("vellum.core.utils")
local version = require("vellum.version")

local M = {}

---@param spec table
---@return boolean
local function spec_is_enabled(spec)
    local enabled = spec.enabled
    if type(enabled) == "function" then
        local ok, result = pcall(enabled)
        return ok and result ~= false
    end
    return enabled ~= false
end

---@return { total: integer, enabled: integer, loaded: integer, disabled: integer, failed: integer }
function M.plugin_counts()
    local counts = { total = 0, enabled = 0, loaded = 0, disabled = 0, failed = 0 }

    if next(state.profile.plugins) ~= nil then
        local dependencies = state.profile.dependencies or {}
        for name, plugin_state in pairs(state.profile.plugins) do
            if not dependencies[name] then
                counts.total = counts.total + 1
                if plugin_state == "loaded" then
                    counts.loaded = counts.loaded + 1
                    counts.enabled = counts.enabled + 1
                elseif plugin_state == "disabled" then
                    counts.disabled = counts.disabled + 1
                elseif plugin_state == "failed" then
                    counts.failed = counts.failed + 1
                    counts.enabled = counts.enabled + 1
                else
                    counts.enabled = counts.enabled + 1
                end
            end
        end
        return counts
    end

    for name, spec in pairs(state.plugins) do
        if not vim.startswith(name, "__") then
            counts.total = counts.total + 1
            if spec_is_enabled(spec) then
                counts.enabled = counts.enabled + 1
            else
                counts.disabled = counts.disabled + 1
            end
        end
    end

    return counts
end

---@return string[]
function M.enabled_lsp_servers()
    local servers = {}
    for name, spec in pairs(state.lsp) do
        if type(spec) == "table" and spec.enabled == true then
            servers[#servers + 1] = name
        end
    end
    table.sort(servers)
    return servers
end

---@return string|nil
function M.vellum_root()
    local init = vim.api.nvim_get_runtime_file("lua/vellum/init.lua", false)[1]
    if init == nil then
        return nil
    end
    return vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(init)))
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
    local counts = M.plugin_counts()
    local root = M.vellum_root()
    local pack_name = version.pack_name()
    local lockfile = vim.fs.joinpath(vim.fn.stdpath("config"), "nvim-pack-lock.json")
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
    if utils.is_vscode then
        platforms[#platforms + 1] = "VS Code"
    end
    if utils.is_neovide then
        platforms[#platforms + 1] = "Neovide"
    end

    local plugins_managed = next(state.profile.plugins) ~= nil
    local plugin_line = ("Plugins      %d total, %d enabled, %d loaded, %d failed, %d disabled"):format(
        counts.total,
        counts.enabled,
        counts.loaded,
        counts.failed,
        counts.disabled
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
function M.show()
    local lines = M.lines()
    local width = 0
    for _, line in ipairs(lines) do
        width = math.max(width, vim.fn.strdisplaywidth(line))
    end

    local height = math.min(#lines, math.max(1, math.floor(vim.fn.winheight(0) * 0.6)))
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

    local win = utils.centered_float({
        buf = buf,
        width = math.min(width + 4, math.max(40, vim.fn.winwidth(0) - 4)),
        height = height,
        title = "Vellum Info",
    })

    utils.config_window(win, buf)
end

return M
