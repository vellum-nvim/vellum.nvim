--- Vellum's composition root.
---
--- `require("vellum")` builds a table; only `setup()` merges config, loads the
--- core, registers the loader, and registers commands. Every other module is
--- side-effect free on require.
local config = require("vellum.config")
local lsp_util = require("vellum.lsp.util")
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
    state.lsp = vim.deepcopy(config.lsp or {})

    if #lsp_util.enabled_servers(state.lsp) == 0 then
        return
    end

    if not vim.tbl_contains(config.extras or {}, "lsp") then
        warn('LSP servers are enabled but the lsp extra is not; add extras = { "lsp" } or a language extra')
    end
end

local function merge_colorschemes()
    local variants = {}
    for name, variant in pairs(require("vellum.plugins.colorschemes").variants) do
        variants[name] = variant
    end
    for name, spec in pairs(config.colorschemes or {}) do
        variants[name] = spec
    end
    state.colorschemes = variants
end

--- Build the effective plugin table from the declarations, extras, user
--- sections, the preset include set, overrides, and `disabled_plugins`.
local function build_plugins()
    local definitions = require("vellum.plugins.specs").build(config, state)
    local extra_plugins = config.extra_plugins or {}
    local user_plugins = config.plugins or {}

    local added = {}
    for name in pairs(extra_plugins) do
        if definitions[name] == nil then
            added[name] = true
        end
    end
    for name in pairs(user_plugins) do
        if definitions[name] == nil then
            added[name] = true
        end
    end

    local plugins = config.merge_plugin_sections(definitions, extra_plugins)
    plugins = config.merge_plugin_sections(plugins, user_plugins)

    local include = {}
    for _, name in ipairs(config.preset_plugins or {}) do
        include[name] = true
    end
    for _, name in ipairs(config.extra_enabled_plugins or {}) do
        if definitions[name] == nil and added[name] ~= true then
            warn(("enabled_plugins lists unknown plugin %q"):format(name))
        else
            include[name] = true
        end
    end
    for name in pairs(added) do
        include[name] = true
    end

    local selected = {}
    for name, section in pairs(plugins) do
        if include[name] then
            selected[name] = section
        end
    end

    for name, mutate in pairs(config.plugin_overrides or {}) do
        local section = selected[name]
        if section ~= nil then
            local replaced
            local ok, err = xpcall(function()
                replaced = mutate(section, config)
            end, debug.traceback)
            if not ok then
                error(("plugin_overrides[%q] failed: %s"):format(name, err), 0)
            end
            if type(replaced) == "table" then
                selected[name] = replaced
            end
        end
    end

    for _, name in ipairs(config.disabled_plugins or {}) do
        if selected[name] ~= nil then
            selected[name] = nil
        elseif definitions[name] == nil and added[name] ~= true then
            warn(("disabled_plugins lists unknown plugin %q"):format(name))
        end
    end

    state.plugins = selected
end

local neovim_profile = {
    lifecycle_commands = true,
    load_core = function()
        require("vellum.core.init").load()
    end,
    after_pack = function()
        require("vellum.plugins.theme").start()
    end,
}

---@param opts table
---@param profile table
local function run(opts, profile)
    config.apply_extras(require("vellum.extras").resolve(opts.extras))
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

    profile.load_core()

    local utils = require("vellum.core.utils")

    for name, map in pairs(config.keymaps or {}) do
        state.keymap[name] = map
    end

    for name, map in pairs(state.keymap) do
        if map == false then
            state.keymap[name] = nil
        end
    end

    local plugins_enabled = not (utils.noplugin or opts.plugins == false)
    if not plugins_enabled then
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

    if plugins_enabled then
        require("vellum.loader").register(state.plugins)
        if profile.lifecycle_commands then
            require("vellum.commands.lifecycle").register()
        end
        if profile.after_pack ~= nil then
            profile.after_pack()
        end
    end

    if config.hooks.after_setup then
        config.hooks.after_setup()
    end
end

---@param opts table?
---@param profile table
---@return table
local function setup_with(opts, profile)
    opts = opts or {}

    if initialized then
        vim.notify("vellum.setup() has already run", vim.log.levels.WARN)
        return M
    end

    -- Keep setup() retryable: an error while merging options or loading core
    -- must not leave the session marked as initialized.
    local ok, err = xpcall(function()
        run(opts, profile)
    end, debug.traceback)
    if not ok then
        error(err, 0)
    end

    initialized = true
    return M
end

--- The only public entry point.
---@param opts table?
---@return table
function M.setup(opts)
    return setup_with(opts, neovim_profile)
end

--- Internal entrypoint for built-in profiles such as `vellum.vscode`.
---@param opts table?
---@param profile table
---@return table
function M._setup(opts, profile)
    return setup_with(opts, profile)
end

M.terminal = require("vellum.core.terminal")
M.utils = require("vellum.core.utils")

return M
