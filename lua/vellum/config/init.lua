--- The assembled Vellum configuration: defaults, extras, user options, and the
--- resolved preset. Only this module owns mutable config state.
local defaults = require("vellum.config.defaults")
local merge = require("vellum.config.merge")
local presets = require("vellum.config.presets")

local config = vim.deepcopy(defaults)
config.presets = presets

--- Merge two tables recursively. Nested maps merge, arrays replace.
---@param base table
---@param override table
---@return table
function config.merge_override(base, override)
    return merge.merge_override(base, override)
end

--- Merge user plugin sections into the default plugin table.
---@param base table<string, table>
---@param user table<string, table>?
---@return table<string, table>
function config.merge_plugin_sections(base, user)
    return merge.merge_plugin_sections(base, user)
end

--- Resolve a preset and its `extends` chain into plugin names.
---@param name string
---@return string[]|nil plugins
---@return string|nil err
function config.resolve_preset(name)
    return merge.resolve_preset(config.presets, name)
end

--- Apply an already-resolved extras bundle before the user options, so the
--- user's tables win.
---@param extras table Result of `require("vellum.extras").resolve()`.
function config.apply_extras(extras)
    config.extras = extras.names
    config.extra_plugins = extras.plugins
    config.extra_enabled_plugins = extras.enabled_plugins
    config.extra_parsers = extras.parsers
    config.lsp = config.merge_override(vim.deepcopy(config.lsp), extras.lsp)
    config.keymaps = vim.tbl_extend("force", config.keymaps, extras.keymaps)
    config.groups = config.merge_override(config.groups, extras.groups)
    merge.append_unique(config.disabled_plugins, extras.disabled_plugins)
end

--- Copy user options into the config and resolve the preset.
---@param opts table?
function config.merge(opts)
    opts = opts or {}
    config.preset_warning = nil

    for _, key in ipairs({
        "leader",
        "localleader",
        "colorscheme",
        "preset",
        "startup_dir",
        "max_file_size",
        "auto_chdir",
    }) do
        if opts[key] ~= nil then
            config[key] = opts[key]
        end
    end

    for _, key in ipairs({
        "chdir_root_pattern",
        "chdir_exclude_filetype",
        "chdir_exclude_buftype",
        "plugin_overrides",
        "ft",
    }) do
        if opts[key] ~= nil then
            config[key] = opts[key]
        end
    end

    if opts.treesitter_parsers ~= nil then
        if type(opts.treesitter_parsers) ~= "table" then
            error("treesitter_parsers must be a list", 0)
        end
        config.treesitter_parsers = opts.treesitter_parsers
    end

    if opts.disabled_plugins ~= nil then
        merge.append_unique(config.disabled_plugins, opts.disabled_plugins)
    end

    if opts.keymaps ~= nil then
        config.keymaps = vim.tbl_extend("force", config.keymaps, opts.keymaps)
    end

    if type(opts.plugins) == "table" then
        config.plugins = opts.plugins
    end

    if opts.lsp then
        config.lsp = config.merge_override(vim.deepcopy(config.lsp), opts.lsp)
    end

    if opts.colorschemes then
        config.colorschemes = opts.colorschemes
    end

    if opts.groups then
        config.groups = config.merge_override(vim.deepcopy(config.groups), opts.groups)
    end

    if opts.hooks then
        config.hooks = vim.tbl_extend("force", config.hooks, opts.hooks)
    end

    local preset_plugins, preset_err = config.resolve_preset(config.preset)
    if preset_plugins == nil then
        config.preset_warning = ("%s; falling back to full"):format(preset_err)
        config.preset = "full"
        preset_plugins = config.resolve_preset("full") or {}
    end
    config.preset_plugins = preset_plugins

    local preset = config.presets[config.preset]
    if opts.treesitter_parsers == nil then
        local parsers
        if preset.treesitter_parsers ~= nil then
            parsers = vim.deepcopy(preset.treesitter_parsers)
        else
            parsers = vim.deepcopy(config.treesitter_parsers)
        end
        merge.append_unique(parsers, config.extra_parsers)
        config.treesitter_parsers = parsers
    end
end

return config
