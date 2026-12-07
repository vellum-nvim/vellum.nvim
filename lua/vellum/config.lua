local default_chdir_root_pattern = {
    ".git",
    ".gitignore",
    "package.json",
    "pyproject.toml",
    ".prettierrc",
    "tsconfig.json",
    "pubspec.yaml",
    "stylua.toml",
    ".stylua.toml",
    "README.md",
}

local config = {
    leader = " ",
    localleader = ",",
    colorscheme = "tokyonight",
    preset = "full",
    startup_dir = "~",
    max_file_size = 1024 * 1024,
    auto_chdir = true,
    chdir_root_pattern = vim.deepcopy(default_chdir_root_pattern),
    _default_chdir_root_pattern = default_chdir_root_pattern,
    mason_aliases = {
        ruff_format = "ruff",
        tex_fmt = "tex-fmt",
    },
    chdir_exclude_filetype = { "NvimTree", "help" },
    chdir_exclude_buftype = { "terminal", "nofile" },
    treesitter_parsers = {
        "c",
        "c_sharp",
        "cpp",
        "css",
        "dockerfile",
        "fish",
        "go",
        "html",
        "ini",
        "javascript",
        "json",
        "latex",
        "lua",
        "markdown",
        "markdown_inline",
        "python",
        "query",
        "rust",
        "toml",
        "typescript",
        "typst",
        "tsx",
        "vim",
        "vimdoc",
        "yaml",
        "bibtex",
    },
    groups = {
        b = "+buffer",
        c = "+comment",
        g = "+git",
        h = "+hop",
        l = "+lsp",
        q = "+quickfix",
        s = "+shell",
        t = "+telescope",
        u = "+utils",
    },
    plugins = {},
    disabled_plugins = {},
    plugin_overrides = {},
    extras = {},
    extra_plugins = {},
    extra_enabled_plugins = {},
    extra_parsers = {},
    preset_plugins = {},
    lsp = {},
    colorschemes = {},
    keymaps = {},
    ft = {},
    hooks = {},
}

--- The positive plugin sets a preset enables. `extends` adds the parent's
--- plugin names; a preset's parser list is its own and is never inherited.
config.presets = {
    minimal = {
        plugins = {
            "autopairs",
            "better-escape",
            "gitsigns",
            "indent-blankline",
            "surround",
            "telescope",
            "todo-comments",
            "treesitter",
            "which-key",
            "cyberdream",
            "everforest",
            "gruvbox",
            "kanagawa",
            "monet",
            "nightfox",
            "tokyonight",
            "vague",
        },
        treesitter_parsers = {
            "json",
            "lua",
            "markdown",
            "markdown_inline",
            "query",
            "toml",
            "vim",
            "vimdoc",
            "yaml",
        },
    },
    balanced = {
        extends = "minimal",
        plugins = {
            "colorizer",
            "dashboard",
            "grug-far",
            "hop",
            "lualine",
            "neogit",
            "render-markdown",
            "scrollview",
            "transparent",
            "tree",
            "ufo",
            "winsep",
        },
        treesitter_parsers = {
            "c",
            "cpp",
            "css",
            "go",
            "html",
            "javascript",
            "json",
            "latex",
            "lua",
            "markdown",
            "markdown_inline",
            "python",
            "query",
            "rust",
            "toml",
            "tsx",
            "typescript",
            "vim",
            "vimdoc",
            "yaml",
        },
    },
    full = {
        extends = "balanced",
    },
    vscode = {
        plugins = {
            "grug-far",
            "hop",
            "autopairs",
            "surround",
        },
        treesitter_parsers = {},
    },
}

local function is_array(value)
    if type(value) ~= "table" then
        return false
    end

    local max = 0
    for key in pairs(value) do
        if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then
            return false
        end
        if key > max then
            max = key
        end
    end

    return max > 0 and max == #value
end

---@param target string[]
---@param values string[]?
local function append_unique(target, values)
    for _, value in ipairs(values or {}) do
        if not vim.tbl_contains(target, value) then
            target[#target + 1] = value
        end
    end
end

--- Resolve a preset and its `extends` chain into the plugin names it enables.
--- A preset without `extends` starts from an empty set, so a preset can define
--- a layer-0 set such as `vscode`.
---@param name string
---@return string[]|nil plugins
---@return string|nil err
function config.resolve_preset(name)
    if type(name) ~= "string" then
        return nil, ("preset must be a name, got %s"):format(type(name))
    end

    local plugins = {}
    local seen = {}
    local current = name

    while current ~= nil do
        if seen[current] then
            return nil, ("preset %q has a cycle"):format(name)
        end
        seen[current] = true

        local preset = config.presets[current]
        if type(preset) ~= "table" then
            if current == name then
                return nil, ("unknown preset %q"):format(name)
            end
            return nil, ("preset %q extends unknown preset %q"):format(name, current)
        end
        if preset.plugins ~= nil and type(preset.plugins) ~= "table" then
            return nil, ("preset %q plugins must be a list"):format(current)
        end
        if preset.extends ~= nil and type(preset.extends) ~= "string" then
            return nil, ("preset %q extends must be a preset name"):format(current)
        end

        append_unique(plugins, preset.plugins)
        current = preset.extends
    end

    table.sort(plugins)
    return plugins
end

function config.merge_override(base, override)
    for key, value in pairs(override) do
        if
            type(value) == "table"
            and type(base[key]) == "table"
            and not is_array(value)
            and not is_array(base[key])
        then
            config.merge_override(base[key], value)
        else
            base[key] = value
        end
    end

    return base
end

--- Merge user plugin sections into the default plugin table.
--- A same-named section keeps its default fields and deep-merges `opts`; set
--- `replace = true` on the user section to replace the default section whole.
---@param defaults table<string, table>
---@param user table<string, table>?
---@return table<string, table>
function config.merge_plugin_sections(defaults, user)
    local result = vim.deepcopy(defaults)

    for name, section in pairs(user or {}) do
        if type(section) ~= "table" then
            error(("plugins[%q] must be a table"):format(name), 0)
        end

        local default = defaults[name]
        if default == nil or section.replace == true then
            local replacement = vim.deepcopy(section)
            replacement.replace = nil
            result[name] = replacement
        else
            local merged = vim.deepcopy(default)
            for key, value in pairs(section) do
                if key ~= "opts" and key ~= "replace" then
                    merged[key] = vim.deepcopy(value)
                end
            end

            local user_opts = section.opts
            if user_opts == false then
                merged.opts = false
                merged._default_opts = nil
            elseif user_opts ~= nil then
                if type(user_opts) == "table" and type(default.opts) == "table" then
                    merged.opts = config.merge_override(vim.deepcopy(default.opts), vim.deepcopy(user_opts))
                else
                    merged.opts = vim.deepcopy(user_opts)
                    if default.opts ~= nil then
                        merged._default_opts = vim.deepcopy(default.opts)
                    end
                end
            end

            result[name] = merged
        end
    end

    return result
end

--- Apply extras before the user options so the user's tables win.
--- Extras contribute plugins, enabled plugin names, LSP overrides, parsers,
--- keymaps, groups, and disabled plugin names.
---@param names string[]?
function config.merge_extras(names)
    if names == nil then
        return
    end
    if type(names) ~= "table" then
        error("extras must be a list of names", 0)
    end

    local extras = require("vellum.extras").resolve(names)
    config.extras = extras.names
    config.extra_plugins = extras.plugins
    config.extra_enabled_plugins = extras.enabled_plugins
    config.lsp = config.merge_override(vim.deepcopy(config.lsp), extras.lsp)
    config.keymaps = vim.tbl_extend("force", config.keymaps, extras.keymaps)
    config.groups = config.merge_override(config.groups, extras.groups)
    config.extra_parsers = extras.parsers
    append_unique(config.disabled_plugins, extras.disabled_plugins)
end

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
        append_unique(config.disabled_plugins, opts.disabled_plugins)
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
        append_unique(parsers, config.extra_parsers)
        config.treesitter_parsers = parsers
    end
end

return config
