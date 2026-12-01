local config = require("vellum.config")
local info = require("vellum.info")
local state = require("vellum.state")
local utils = require("vellum.core.utils")
local version = require("vellum.version")

local M = {}

---@param message string
---@param error string
---@return string
local function first_line(message, error)
    local line = vim.split(error, "\n", { plain = true })[1]
    return ("%s: %s"):format(message, line or "unknown error")
end

local function check_metadata()
    vim.health.start("Vellum")

    vim.health.info(("Version: %s (%s)"):format(version.version, version.tag))
    vim.health.info(("Repository: %s"):format(version.repository))
    vim.health.info(("Neovim: %s"):format(utils.version))
    vim.health.info(("Minimum supported Neovim: %s"):format(version.min_neovim))
    vim.health.info(("Preset: %s"):format(config.preset))
    vim.health.info(("Extras: %s"):format(#config.extras > 0 and table.concat(config.extras, ", ") or "none"))
    vim.health.info(("Config: %s"):format(vim.fn.stdpath("config")))
    vim.health.info(("Vellum: %s"):format(info.vellum_root() or "not found on runtimepath"))

    if type(vim.pack) ~= "table" then
        vim.health.error("vim.pack is unavailable. Vellum requires Neovim 0.12 or newer.")
    else
        vim.health.ok("vim.pack is available.")
    end

    if version.neovim_is_supported() then
        vim.health.ok("The Neovim version satisfies the minimum requirement.")
    else
        vim.health.error(("Neovim %s is too old; upgrade to %s or newer."):format(utils.version, version.min_neovim))
    end

    if vim.fn.executable("git") == 1 then
        vim.health.ok("git is installed.")
    else
        vim.health.error("git is missing; vim.pack cannot install or update plugins.")
    end

    local lockfile = vim.fs.joinpath(vim.fn.stdpath("config"), "nvim-pack-lock.json")
    if vim.uv.fs_stat(lockfile) then
        vim.health.info(("Lockfile: %s"):format(lockfile))
    else
        vim.health.info("No nvim-pack-lock.json yet; it is created by the first vim.pack operation.")
    end
end

local function check_plugins()
    vim.health.start("Vellum Plugins")

    if next(state.profile.plugins) == nil then
        vim.health.info("Plugins are not managed in this session (--noplugin or plugins = false).")
        return
    end

    local counts = info.plugin_counts()
    vim.health.info(
        ("%d total, %d enabled, %d loaded, %d failed, %d disabled"):format(
            counts.total,
            counts.enabled,
            counts.loaded,
            counts.failed,
            counts.disabled
        )
    )

    if counts.failed == 0 then
        vim.health.ok("No plugin failed to load.")
    else
        for name, err in pairs(state.profile.errors) do
            vim.health.error(first_line(name, err), { "Run :VellumCheck to reproduce the failure." })
        end
    end
end

local function check_lsp()
    vim.health.start("Vellum LSP")

    local servers = info.enabled_lsp_servers()
    if #servers == 0 then
        vim.health.info("No LSP server is enabled. Enable servers in the `lsp` table passed to setup().")
    else
        vim.health.info(("Enabled servers: %s"):format(table.concat(servers, ", ")))
    end

    local formatters = {}
    for _, spec in pairs(state.lsp) do
        if type(spec) == "table" and spec.enabled == true and spec.formatter ~= nil then
            local names = spec.formatter
            if type(names) == "string" then
                names = { names }
            end
            for _, name in ipairs(names) do
                formatters[name] = true
            end
        end
    end

    local formatter_names = vim.tbl_keys(formatters)
    table.sort(formatter_names)
    if #formatter_names > 0 then
        vim.health.info(("Formatters: %s"):format(table.concat(formatter_names, ", ")))
    end

    if config.treesitter_parsers and #config.treesitter_parsers > 0 then
        vim.health.info(("%d treesitter parsers configured."):format(#config.treesitter_parsers))
    end
end

function M.check()
    check_metadata()
    check_plugins()
    check_lsp()

    require("vellum.core.health").check()
end

return M
