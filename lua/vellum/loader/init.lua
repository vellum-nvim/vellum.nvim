--- The Vellum plugin loader.
---
--- This module defines functions only. `require("vellum.loader")` does not
--- call `vim.pack.add()`, register triggers, or create user commands; the
--- composition root calls `register()` once the effective plugin table
--- exists.
---
--- A section name is the public identity everywhere: `load()`, `build()`,
--- `packadd()`, `pack_name()`, and the profile all take the section name.
--- The `vim.pack` repository name (the pack name) is derived here and never
--- used as a key outside this module.
local build = require("vellum.loader.build")
local opts = require("vellum.loader.opts")
local state = require("vellum.state")
local triggers = require("vellum.loader.triggers")

local M = {}

--- Every registered section, keyed by section name.
---@type table<string, { section: string, pack: string, spec: table, plugin: table, path: string? }>
local handles = {}

--- The plugin definition of every registered section.
---@type table<string, table>
local sources = {}

--- The `vim.pack` spec of every repository, keyed by pack name.
---@type table<string, table>
local spec_index = {}

--- Pack name of every registered top-level section.
---@type table<string, string>
local top_level_packs = {}

--- Pack names that this session has already `:packadd`ed.
---@type table<string, boolean>
local loaded_packs = {}

--- Registered load functions, keyed by section name.
---@type table<string, function>
local load_functions = {}

---@type table[]
local specs = {}

local augroup
local registered = false

---@type vellum.loader.Triggers|nil
local trigger_registry

---@param path string
---@return string
local function get_pack_name(path)
    local parts = vim.fn.split(path, "/")
    local name = parts[#parts] or ""
    return (name:gsub("%.git$", ""))
end

---@param version any
---@return any
local function resolve_version(version)
    if type(version) ~= "string" then
        return version
    end
    local ok, range = pcall(vim.version.range, version)
    if ok and range ~= nil then
        return range
    end
    return version
end

---@param section string
---@param message string
local function notify_load_error(section, message)
    vim.schedule(function()
        vim.notify(("Failed to load %s: %s"):format(section, message), vim.log.levels.ERROR)
    end)
end

---@param section string
---@param trigger { type: string, value: string? }
local function mark_trigger(section, trigger)
    if state.profile.plugins_trigger[section] == nil then
        state.profile.plugins_trigger[section] = trigger
    end
end

--- Register one section and, recursively, its dependency specs.
---@param section string|nil
---@param plugin table
---@param is_dependency boolean
local function add(section, plugin, is_dependency)
    local pack = get_pack_name(plugin[1])
    local src = plugin[1]
    if not vim.startswith(src, "http") then
        src = "https://github.com/" .. src
    end

    if is_dependency then
        if top_level_packs[pack] == nil then
            state.profile.dependencies[pack] = true
            state.profile.plugins[pack] = state.profile.plugins[pack] or "not loaded"
        end
    else
        top_level_packs[pack] = section
        sources[section] = plugin
        state.profile.plugins[section] = "not loaded"
    end

    local existing = spec_index[pack]
    if existing == nil then
        local spec = {
            src = src,
            version = resolve_version(plugin.version),
            data = { priority = plugin.priority or 100 },
        }
        if is_dependency then
            spec.data.is_dependency = true
        else
            spec.data.section = section
        end
        spec_index[pack] = spec
        specs[#specs + 1] = spec
    elseif not is_dependency and existing.data.is_dependency == true then
        -- A section owns a repository that another section depends on. Promote
        -- the dependency spec instead of registering it twice.
        existing.data.is_dependency = nil
        existing.data.section = section
        existing.data.priority = plugin.priority or 100
        existing.src = src
        existing.version = resolve_version(plugin.version) or existing.version
    end

    if not is_dependency and handles[section] == nil then
        local spec = spec_index[pack]
        if spec ~= nil and spec.data.section == section then
            handles[section] = { section = section, pack = pack, spec = spec, plugin = plugin }
        end
    end

    if type(plugin.dependencies) == "table" then
        for _, dependency in ipairs(plugin.dependencies) do
            if type(dependency) == "string" then
                dependency = { dependency }
            end
            if type(dependency) == "table" then
                add(nil, dependency, true)
            end
        end
    end
end

---@param name string
local function packadd_once(name)
    if loaded_packs[name] then
        return
    end
    vim.cmd.packadd(name)
    loaded_packs[name] = true
end

---@param source table
local function packadd_dependencies(source)
    if type(source.dependencies) ~= "table" then
        return
    end

    local seen = {}

    local function packadd(dependency)
        local plugin = dependency
        if type(plugin) == "string" then
            plugin = { plugin }
        end
        if type(plugin) ~= "table" then
            return
        end

        local pack = get_pack_name(plugin[1])
        if seen[pack] then
            return
        end
        seen[pack] = true

        packadd_once(pack)
        if top_level_packs[pack] == nil then
            state.profile.plugins[pack] = "loaded"
            if state.profile.plugins_trigger[pack] == nil then
                state.profile.plugins_trigger[pack] = { type = "dependency", value = get_pack_name(source[1]) }
            end
        end

        for _, nested in ipairs(plugin.dependencies or {}) do
            packadd(nested)
        end
    end

    for _, dependency in ipairs(source.dependencies) do
        packadd(dependency)
    end
end

---@param path string
local function source_after_plugin(path)
    if vim.v.vim_did_enter == 0 then
        return
    end

    for _, file in ipairs(vim.fn.glob(path .. "/after/plugin/**/*.{vim,lua}", false, true)) do
        vim.cmd.source({ file, magic = { file = false } })
    end
end

--- Find the module a plugin expects to be `require`d for `setup()`.
---@param path string
---@param pack string
---@return string|nil
local function detect_main(path, pack)
    local options = vim.list.unique({
        (string.gsub(pack, "%.lua$", "")),
        pack,
        (string.gsub(pack, "%.nvim$", "")),
        (string.gsub(pack, "%-nvim$", "")),
        (string.gsub(pack, "^nvim%-", "")),
    })

    for _, option in ipairs(options) do
        local file = vim.uv.fs_stat(vim.fs.joinpath(path, "lua", option .. ".lua"))
        local init = vim.uv.fs_stat(vim.fs.joinpath(path, "lua", option, "init.lua"))
        if file or init then
            return option
        end
    end
end

---@param source table
---@return boolean
local function load_immediately(source)
    local lazy = source.lazy
    if lazy == nil then
        return source.cmd == nil and source.event == nil and source.ft == nil and source.keys == nil
    end
    if type(lazy) == "function" then
        lazy = lazy()
    end
    return lazy ~= true
end

---@param path string
---@param section string
local function record_colorschemes(path, section)
    local colors_dir = vim.fs.joinpath(path, "colors")
    if not vim.uv.fs_stat(colors_dir) then
        return
    end

    local dir = vim.uv.fs_scandir(colors_dir)
    if dir == nil then
        return
    end

    while true do
        local item, item_type = vim.uv.fs_scandir_next(dir)
        if item == nil then
            break
        end
        if item_type == "file" and (string.match(item, "%.vim$") or string.match(item, "%.lua$")) then
            state.colorscheme_plugins[vim.split(item, "%.")[1]] = section
        end
    end
end

--- The `vim.pack.add()` load callback for one installed spec.
---@param plug_data { spec: table, path: string }
local function on_load(plug_data)
    local path = plug_data.path
    local spec = plug_data.spec
    local section = spec.data and spec.data.section
    if section == nil then
        -- Dependency repositories have no configuration of their own.
        return
    end

    local handle = handles[section]
    if handle == nil then
        return
    end

    handle.path = path
    handle.pack = spec.name or handle.pack
    local source = handle.plugin

    if type(source.init) == "function" then
        source.init()
    end

    record_colorschemes(path, section)

    local load_function = function()
        packadd_dependencies(source)
        packadd_once(handle.pack)
        source_after_plugin(path)

        local resolved = opts.resolve(source)
        if type(source.config) == "function" then
            source.config(resolved)
        else
            local main = source.main
            if main == nil then
                main = detect_main(path, handle.pack)
            end
            if main ~= nil then
                local module_ok, module = pcall(require, main)
                if not module_ok then
                    error(("failed to require %q: %s"):format(main, module), 0)
                end
                if type(module) == "table" and type(module.setup) == "function" then
                    module.setup(resolved)
                end
            end
        end

        vim.api.nvim_exec_autocmds("User", { pattern = "VellumAfter " .. section })
        state.profile.plugins[section] = "loaded"
    end

    if load_immediately(source) then
        load_functions[section] = load_function
        local ok, err = M.load(section)
        if not ok then
            notify_load_error(section, err or "unknown error")
        end
        mark_trigger(section, { type = "init" })
        return
    end

    load_functions[section] = trigger_registry:add(section, source, load_function)
end

--- Load one plugin section registered with the Vellum loader.
--- A failed plugin is marked as `failed` and its error is kept for
--- `:VellumCheck` and `:VellumProfile` instead of aborting the caller.
---@param section string
---@return boolean ok
---@return string|nil err
function M.load(section)
    if state.profile.plugins[section] == "loaded" then
        return true
    end

    if handles[section] == nil then
        return false, ("%s is not a configured plugin section"):format(section)
    end

    local load_function = load_functions[section]
    if load_function == nil then
        return false, ("%s is not installed"):format(section)
    end

    local ok, err = xpcall(load_function, debug.traceback)
    if not ok then
        state.profile.plugins[section] = "failed"
        state.profile.errors[section] = err
        return false, err
    end

    state.profile.errors[section] = nil
    state.profile.plugins[section] = "loaded"
    return true
end

--- Names of sections that have a load function in this session.
---@return string[]
function M.registered()
    return vim.tbl_keys(load_functions)
end

--- Whether a section is registered and ready to load.
---@param section string
---@return boolean
function M.is_registered(section)
    return load_functions[section] ~= nil
end

--- Whether a section is part of the effective plugin table.
---@param section string
---@return boolean
function M.is_configured(section)
    return handles[section] ~= nil
end

--- The `vim.pack` name of a configured section.
---@param section string
---@return string|nil
function M.pack_name(section)
    local handle = handles[section]
    return handle and handle.pack or nil
end

--- Every configured section name, sorted.
---@return string[]
function M.sections()
    local names = vim.tbl_keys(handles)
    table.sort(names)
    return names
end

--- Every pack name managed by this loader, sorted.
---@return string[]
function M.pack_names()
    local names = vim.tbl_keys(spec_index)
    table.sort(names)
    return names
end

--- Every pack name managed by this loader, as a set.
---@return table<string, boolean>
function M.managed_packs()
    local names = {}
    for pack in pairs(spec_index) do
        names[pack] = true
    end
    return names
end

--- `:packadd` a section without running its `config`, for plugins such as
--- colorschemes that the theme applies directly.
---@param section string
---@return boolean ok
---@return string|nil err
function M.packadd(section)
    local handle = handles[section]
    if handle == nil then
        return false, ("%s is not a configured plugin section"):format(section)
    end
    if handle.path == nil then
        return false, ("%s is not installed"):format(section)
    end

    packadd_once(handle.pack)
    state.profile.plugins[section] = "loaded"
    return true
end

--- Effective plugin counts: sections only, dependencies excluded.
--- Falls back to `state.plugins` when the loader never registered.
---@return { total: integer, enabled: integer, loaded: integer, failed: integer }
function M.counts()
    local counts = { total = 0, enabled = 0, loaded = 0, failed = 0 }

    if next(state.profile.plugins) ~= nil then
        local dependencies = state.profile.dependencies or {}
        for name, plugin_state in pairs(state.profile.plugins) do
            if not dependencies[name] then
                counts.total = counts.total + 1
                counts.enabled = counts.enabled + 1
                if plugin_state == "loaded" then
                    counts.loaded = counts.loaded + 1
                elseif plugin_state == "failed" then
                    counts.failed = counts.failed + 1
                end
            end
        end
        return counts
    end

    for _ in pairs(state.plugins) do
        counts.total = counts.total + 1
        counts.enabled = counts.enabled + 1
    end

    return counts
end

--- Sections that declare a build step, in sorted order.
---@return string[]
function M.build_names()
    local names = {}
    for section, plugin in pairs(state.plugins) do
        if plugin.build ~= nil then
            names[#names + 1] = section
        end
    end
    table.sort(names)
    return names
end

--- Run one section's build step on demand.
---@param section string
---@return boolean ok
---@return string|nil err
function M.build(section)
    local plugin = state.plugins[section]
    if plugin == nil then
        return false, ("unknown plugin %q"):format(section)
    end
    if plugin.build == nil then
        return false, ("%s has no build step"):format(section)
    end

    local handle = handles[section]
    if handle == nil then
        return false, ("%s is not registered with the Vellum loader"):format(section)
    end

    local path = build.installed_path(handle.pack)
    if path == nil then
        return false, ("%s is not installed"):format(section)
    end

    packadd_dependencies(plugin)
    packadd_once(handle.pack)
    return build.run(section, plugin, path)
end

--- Register the effective plugin table with `vim.pack` and install triggers.
--- This is the only entry point that produces loader side effects.
---@param plugins table<string, table>?
function M.register(plugins)
    if registered then
        return
    end
    registered = true

    plugins = plugins or state.plugins
    local names = vim.tbl_keys(plugins)
    table.sort(names)
    for _, section in ipairs(names) do
        add(section, plugins[section], false)
    end

    -- Top-level sections come first so `vim.pack` keeps the real section spec
    -- when a dependency points at the same repository. The remaining sort is
    -- stable: priority, then the section name.
    table.sort(specs, function(a, b)
        local a_dependency = a.data.is_dependency == true and 1 or 0
        local b_dependency = b.data.is_dependency == true and 1 or 0
        if a_dependency ~= b_dependency then
            return a_dependency < b_dependency
        end

        local a_priority = a.data.priority or 100
        local b_priority = b.data.priority or 100
        if a_priority ~= b_priority then
            return a_priority < b_priority
        end

        return (a.data.section or a.data.pack or a.src) < (b.data.section or b.data.pack or b.src)
    end)

    -- A repository can be both a configured section and another section's
    -- dependency. It is not a dependency for counting and display purposes,
    -- and the pack-keyed placeholder must not survive alongside the section.
    for pack, section in pairs(top_level_packs) do
        state.profile.dependencies[pack] = nil
        if pack ~= section then
            state.profile.plugins[pack] = nil
        end
    end

    augroup = vim.api.nvim_create_augroup("VellumPack", { clear = true })

    -- Created before `vim.pack.add()` so a first install runs its build step.
    vim.api.nvim_create_autocmd("PackChanged", {
        group = augroup,
        callback = function(ev)
            if ev.data.kind ~= "update" and ev.data.kind ~= "install" then
                return
            end

            local section = ev.data.spec.data and ev.data.spec.data.section
            if section == nil then
                return
            end

            local handle = handles[section]
            if handle == nil or handle.plugin.build == nil then
                return
            end

            local plugin = handle.plugin
            packadd_dependencies(plugin)
            if not ev.data.active then
                packadd_once(handle.pack)
            end

            vim.schedule(function()
                local ok, err = build.run(section, plugin, ev.data.path)
                if not ok and err ~= nil then
                    vim.notify("Vellum: " .. err, vim.log.levels.WARN)
                end
            end)
        end,
    })

    trigger_registry = triggers.new({
        group = augroup,
        load = M.load,
        notify_error = notify_load_error,
    })

    vim.pack.add(specs, { confirm = false, load = on_load })

    trigger_registry:install(M.load, notify_load_error)

    vim.api.nvim_create_autocmd("VimEnter", {
        group = augroup,
        once = true,
        callback = function()
            local second, microsecond = vim.uv.gettimeofday()
            if second ~= nil then
                state.profile.startup_time = second * 1e9 + microsecond * 1000 - vim.v.starttime
            end
            vim.schedule(function()
                vim.api.nvim_exec_autocmds("User", { pattern = "VeryLazy" })
            end)
        end,
    })

    -- The theme fires `VellumAfter colorscheme`; lazy plugins that wait for
    -- `VellumLoad` start only after a real buffer is current.
    vim.api.nvim_create_autocmd("User", {
        pattern = "VellumAfter colorscheme",
        callback = function()
            local function should_trigger()
                return vim.bo.filetype ~= "dashboard" and vim.api.nvim_buf_get_name(0) ~= ""
            end

            local function trigger()
                vim.api.nvim_exec_autocmds("User", { pattern = "VellumLoad" })
            end

            if should_trigger() then
                trigger()
                return
            end

            local vellum_load = 0
            vellum_load = vim.api.nvim_create_autocmd("BufEnter", {
                callback = function()
                    if should_trigger() then
                        trigger()
                        vim.api.nvim_del_autocmd(vellum_load)
                    end
                end,
            })
        end,
    })
end

return M
