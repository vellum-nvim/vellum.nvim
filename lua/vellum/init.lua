local config = require("vellum.config")
local state = require("vellum.state")

local M = {
    config = config,
    state = state,
    version = require("vellum.version"),
}

local initialized = false

---@param message string
local function warn(message)
    vim.schedule(function()
        vim.notify("vellum: " .. message, vim.log.levels.WARN)
    end)
end

local function merge_lsp()
    local defaults = require("vellum.lsp.lsp")
    for name, override in pairs(config.lsp or {}) do
        if defaults[name] == nil then
            warn(("lsp[%q] is not a built-in server; treating it as a custom server"):format(name))
        end
        defaults[name] = config.merge_override(defaults[name] or {}, override)
    end
    state.lsp = defaults
end

local function merge_colorschemes()
    local defaults = require("vellum.plugins.colorscheme")
    for name, spec in pairs(config.colorschemes or {}) do
        defaults[name] = spec
    end
    state.colorschemes = defaults
end

local function build_plugins()
    local defaults = require("vellum.plugins.config").build(config, state)
    local plugins = config.merge_plugin_sections(defaults, config.extra_plugins or {})
    plugins = config.merge_plugin_sections(plugins, config.plugins or {})

    for _, name in ipairs(config.disabled_plugins or {}) do
        if plugins[name] then
            plugins[name].enabled = false
        else
            warn(("disabled_plugins lists unknown plugin %q"):format(name))
        end
    end

    for name, mutate in pairs(config.plugin_overrides or {}) do
        if plugins[name] then
            local replaced = mutate(plugins[name], config)
            if type(replaced) == "table" then
                plugins[name] = replaced
            end
        else
            warn(("plugin_overrides lists unknown plugin %q"):format(name))
        end
    end

    state.plugins = plugins
end

local function run(opts)
    config.merge_extras(opts.extras)
    config.merge(opts)

    if config.preset_warning then
        warn(config.preset_warning)
    end

    if vim.g.mapleader == nil or vim.g.mapleader == "" then
        vim.g.mapleader = config.leader
    end
    if vim.g.maplocalleader == nil or vim.g.maplocalleader == "" then
        vim.g.maplocalleader = config.localleader
    end
    config.leader = vim.g.mapleader
    config.localleader = vim.g.maplocalleader

    state.symbols = require("vellum.core.symbols")

    merge_lsp()
    merge_colorschemes()
    build_plugins()

    if config.hooks.before_core then
        config.hooks.before_core()
    end

    require("vellum.core.init").load()

    local utils = require("vellum.core.utils")

    if utils.is_vscode then
        require("vellum.core.vscode").apply(state.keymap)
    end

    for name, map in pairs(config.keymaps or {}) do
        state.keymap[name] = map
    end

    for name, map in pairs(state.keymap) do
        if map == false then
            state.keymap[name] = nil
        end
    end

    if utils.noplugin or opts.plugins == false then
        state.keymap.plugin_profile = nil
    end

    utils.group_map(state.keymap)

    local ft_module = require("vellum.core.ft")
    local ft = vim.deepcopy(ft_module.defaults)

    for pattern, callback in pairs(config.ft or {}) do
        local default = ft_module.defaults[pattern]
        if default then
            ft[pattern] = function()
                default()
                callback()
            end
        else
            ft[pattern] = callback
        end
    end

    for pattern, callback in pairs(ft) do
        ft_module.set(pattern, callback)
    end

    if not (utils.noplugin or opts.plugins == false) then
        require("vellum.plugins.pack")
    end

    if config.hooks.after_setup then
        config.hooks.after_setup()
    end
end

function M.setup(opts)
    opts = opts or {}

    if initialized then
        vim.notify("vellum.setup() has already run", vim.log.levels.WARN)
        return M
    end

    -- Keep setup() retryable: an error while merging options or loading core
    -- must not leave the session marked as initialized.
    local ok, err = xpcall(function()
        run(opts)
    end, debug.traceback)
    if not ok then
        error(err, 0)
    end

    initialized = true
    return M
end

M.terminal = require("vellum.core.terminal")
M.utils = require("vellum.core.utils")

return M
