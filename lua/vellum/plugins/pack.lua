local M = {}

local specs = {}
local priorities = {}
local config = require("vellum.config")
local opts_resolver = require("vellum.plugins.opts")
local state = require("vellum.state")
local utils = require("vellum.core.utils")
local is_vscode = utils.is_vscode

--- Plugin sections keyed by their internal name. `state.plugins` only holds
--- top-level sections; dependencies are kept here so they never leak into
--- `:VellumConfig` or the plugin counts.
---@type table<string, table>
local sources = {}

--- Pack names of top-level sections, used to distinguish a real dependency
--- from a plugin that is also configured directly.
---@type table<string, boolean>
local top_level_packs = {}

--- Pack names that Vellum has already `:packadd`ed in this session.
---@type table<string, boolean>
local loaded_packs = {}

--- The spec registered for each pack name. A repository can appear both as a
--- section and as a dependency; keep one spec and let the section form win.
---@type table<string, table>
local spec_index = {}

local function get_spec_name(path)
    local parts = vim.fn.split(path, "/")
    local name = parts[#parts] or ""
    return (name:gsub("%.git$", ""))
end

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

---@param plugin table
---@return boolean
local function is_enabled(plugin)
    local enabled = plugin.enabled
    if type(enabled) == "function" then
        enabled = enabled()
    end
    if enabled == false then
        return false
    end
    return not is_vscode or plugin.vscode == true
end

--- Register one section and, recursively, its dependencies.
---@param plugin table
---@param is_dependency boolean?
---@param name string?
local function packadd(plugin, is_dependency, name)
    local pack_name = get_spec_name(plugin[1])
    local key = name
    if key == nil or #key == 0 then
        key = "__" .. plugin[1]
    end
    sources[key] = plugin

    if not is_enabled(plugin) then
        state.profile.plugins[pack_name] = "disabled"
        return
    end

    if is_dependency == true then
        if not top_level_packs[pack_name] then
            state.profile.dependencies[pack_name] = true
            state.profile.plugins[pack_name] = state.profile.plugins[pack_name] or "not loaded"
        end
    else
        top_level_packs[pack_name] = true
        state.profile.plugins[pack_name] = "not loaded"
    end

    local src = plugin[1]
    if not vim.startswith(src, "http") then
        src = "https://github.com/" .. src
    end

    local existing = spec_index[pack_name]
    if existing == nil then
        local spec = { src = src, version = resolve_version(plugin.version), data = {} }
        if is_dependency == true then
            spec.data.is_dependency = true
        end
        spec.data.pretty_name = key
        spec_index[pack_name] = spec
        specs[#specs + 1] = spec
        priorities[key] = plugin.priority or 100
    elseif is_dependency ~= true and existing.data.is_dependency == true then
        -- A section owns a repository that another section depends on. Promote
        -- the dependency spec instead of registering it twice.
        existing.data.is_dependency = nil
        existing.data.pretty_name = key
        existing.src = src
        existing.version = resolve_version(plugin.version) or existing.version
        priorities[key] = plugin.priority or 100
    end

    if type(plugin.dependencies) == "table" then
        for _, dependency in ipairs(plugin.dependencies) do
            if type(dependency) == "string" then
                dependency = { dependency }
            end

            if type(dependency) == "table" then
                packadd(dependency, true)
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

local function packadd_all_dependencies(source)
    if type(source.dependencies) == "table" then
        for _, dependency in ipairs(source.dependencies) do
            if type(dependency) == "table" then
                dependency = dependency[1]
            end
            local name = get_spec_name(dependency)
            if not top_level_packs[name] then
                state.profile.plugins[name] = "loaded"
                if state.profile.plugins_trigger[name] == nil then
                    state.profile.plugins_trigger[name] = { type = "dependency", value = get_spec_name(source[1]) }
                end
            end
            packadd_once(name)
        end
    end
end

---@param pack_name string
---@return string|nil
local function installed_path(pack_name)
    local ok, plugins = pcall(vim.pack.get)
    if not ok then
        return nil
    end
    for _, plugin in ipairs(plugins) do
        if plugin.spec.name == pack_name then
            return plugin.path
        end
    end
    return nil
end

--- Run a section's build step. Builds run after a plugin is installed or
--- updated and on demand through `:VellumBuild`.
---@param name string
---@param plugin table
---@param path string
---@return boolean ok
---@return string|nil err
local function run_build(name, plugin, path)
    local build = plugin.build
    if build == nil then
        return false, ("%s has no build step"):format(name)
    end

    vim.notify(("Vellum: running build for %s"):format(name), vim.log.levels.INFO)

    if type(build) == "string" then
        if vim.startswith(build, ":") then
            local ok, err = pcall(vim.cmd, build)
            if not ok then
                return false, ("build failed for %s: %s"):format(name, err)
            end
            return true
        end

        local shell = utils.is_windows and { "cmd", "/c", build } or { "bash", "-c", build }
        vim.system(shell, { cwd = path, text = true }, function(out)
            if out.code == 0 then
                return
            end
            vim.schedule(function()
                local detail = vim.trim(out.stderr or "")
                if detail == "" then
                    detail = ("exit code %d"):format(out.code)
                end
                vim.notify(("Vellum: build failed for %s: %s"):format(name, detail), vim.log.levels.WARN)
            end)
        end)
        return true
    end

    local ok, err = pcall(build)
    if not ok then
        return false, ("build failed for %s: %s"):format(name, err)
    end
    return true
end

-- Sort section names so the order of `init()` and immediately loaded plugins
-- does not depend on Lua's hash order.
local section_names = vim.tbl_keys(state.plugins)
table.sort(section_names)
for _, name in ipairs(section_names) do
    packadd(state.plugins[name], false, name)
end

-- Top-level sections come first so `vim.pack` keeps the real section spec when
-- a dependency points at the same repository. The remaining sort is stable:
-- priority, then the section name.
table.sort(specs, function(a, b)
    local a_dependency = a.data.is_dependency == true and 1 or 0
    local b_dependency = b.data.is_dependency == true and 1 or 0
    if a_dependency ~= b_dependency then
        return a_dependency < b_dependency
    end

    local a_priority = priorities[a.data.pretty_name] or 100
    local b_priority = priorities[b.data.pretty_name] or 100
    if a_priority ~= b_priority then
        return a_priority < b_priority
    end

    return a.data.pretty_name < b.data.pretty_name
end)

-- A repository can be both a configured section and another section's
-- dependency. It is not a dependency for counting and display purposes.
for pack_name in pairs(top_level_packs) do
    state.profile.dependencies[pack_name] = nil
end

local augroup = vim.api.nvim_create_augroup("VellumPack", { clear = true })

vim.api.nvim_create_autocmd("PackChanged", {
    group = augroup,
    callback = function(ev)
        if ev.data.kind ~= "update" and ev.data.kind ~= "install" then
            return
        end

        local pretty_name = ev.data.spec.data.pretty_name
        if pretty_name == nil then
            return
        end

        local plugin = sources[pretty_name]
        if plugin == nil or plugin.build == nil then
            return
        end

        local name = ev.data.spec.name or pretty_name
        packadd_all_dependencies(plugin)
        if not ev.data.active then
            packadd_once(get_spec_name(plugin[1]))
        end

        vim.schedule(function()
            local ok, err = run_build(name, plugin, ev.data.path)
            if not ok and err ~= nil then
                vim.notify("Vellum: " .. err, vim.log.levels.WARN)
            end
        end)
    end,
})

---@type table<vim.api.keyset.events, string[]>
local event_load = {}
---@type table<string, string[]>
local ft_load = {}

---@type table<string, function>
local load_functions = {}

local function notify_load_error(name, err)
    vim.schedule(function()
        vim.notify(("Failed to load %s: %s"):format(name, err), vim.log.levels.ERROR)
    end)
end

--- Load one plugin registered with the Vellum loader.
--- A failed plugin is marked as `failed` and its error is kept for
--- `:VellumCheck` and `:VellumProfile` instead of aborting the caller.
---@param name string
---@return boolean ok
---@return string|nil err
function M.load(name)
    if state.profile.plugins[name] == "loaded" then
        return true
    end

    local load_function = load_functions[name]
    if load_function == nil then
        return false, "plugin is not registered with the Vellum loader"
    end

    local ok, err = xpcall(load_function, debug.traceback)
    if not ok then
        state.profile.plugins[name] = "failed"
        state.profile.errors[name] = err
        return false, err
    end

    state.profile.errors[name] = nil
    return true
end

--- Names of plugins that have a load function in this session.
---@return string[]
function M.registered()
    return vim.tbl_keys(load_functions)
end

---@param name string
---@return boolean
function M.is_registered(name)
    return load_functions[name] ~= nil
end

--- Sections that declare a build step, in sorted order.
---@return string[]
function M.build_names()
    local names = {}
    for name, plugin in pairs(state.plugins) do
        if plugin.build ~= nil and is_enabled(plugin) then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    return names
end

--- Run one section's build step on demand, mirroring `:Lazy build`.
---@param name string
---@return boolean ok
---@return string|nil err
function M.build(name)
    local plugin = state.plugins[name]
    if plugin == nil then
        return false, ("unknown plugin %q"):format(name)
    end
    if not is_enabled(plugin) then
        return false, ("%s is disabled"):format(name)
    end
    if plugin.build == nil then
        return false, ("%s has no build step"):format(name)
    end

    local pack_name = get_spec_name(plugin[1])
    local path = installed_path(pack_name)
    if path == nil then
        return false, ("%s is not installed"):format(name)
    end

    packadd_all_dependencies(plugin)
    packadd_once(pack_name)
    return run_build(name, plugin, path)
end

local function source_after_plugin(path)
    if vim.v.vim_did_enter == 0 then
        return
    end

    for _, file in ipairs(vim.fn.glob(path .. "/after/plugin/**/*.{vim,lua}", false, true)) do
        vim.cmd.source({ file, magic = { file = false } })
    end
end

vim.pack.add(specs, {
    confirm = false,
    load = function(plug_data)
        local path = plug_data.path
        local spec = plug_data.spec
        local name = spec.name or ""

        local data = spec.data
        local source = sources[data.pretty_name]
        if source == nil then
            return
        end

        if type(source.init) == "function" then
            source.init()
        end

        local possible_colors_dir = vim.fs.joinpath(path, "colors")
        if vim.uv.fs_stat(possible_colors_dir) then
            local dir = vim.uv.fs_scandir(possible_colors_dir)
            if dir ~= nil then
                while true do
                    local item, item_type = vim.uv.fs_scandir_next(dir)
                    if
                        item_type == "file"
                        and item ~= nil
                        and (string.match(item, "%.vim$") or string.match(item, "%.lua$"))
                    then
                        local colorscheme = vim.split(item, "%.")[1]
                        state.colorscheme_plugins[colorscheme] = name
                    else
                        if item == nil then
                            break
                        end
                    end
                end
            end
        end

        if data.is_dependency == true then
            return
        end

        local load_function = function()
            packadd_all_dependencies(source)

            packadd_once(name)
            source_after_plugin(path)

            local opts = opts_resolver.resolve(source)

            if type(source.config) == "function" then
                source.config(opts)
            else
                local main = source.main
                if main == nil then
                    local options = vim.list.unique({
                        (string.gsub(name, "%.lua$", "")),
                        name,
                        (string.gsub(name, "%.nvim$", "")),
                        (string.gsub(name, "%-nvim$", "")),
                        (string.gsub(name, "^nvim%-", "")),
                    })

                    for _, option in ipairs(options) do
                        local file = vim.uv.fs_stat(vim.fs.joinpath(path, "lua", option .. ".lua"))
                        local init = vim.uv.fs_stat(vim.fs.joinpath(path, "lua", option, "init.lua"))
                        if file or init then
                            main = option
                            break
                        end
                    end
                end

                if main ~= nil then
                    local module_ok, module = pcall(require, main)
                    if not module_ok then
                        error(("failed to require %q: %s"):format(main, module), 0)
                    end
                    if type(module) == "table" and type(module.setup) == "function" then
                        module.setup(opts)
                    end
                end
            end

            vim.api.nvim_exec_autocmds("User", { pattern = "VellumAfter " .. data.pretty_name })
            state.profile.plugins[name] = "loaded"
        end

        if
            (type(source.lazy) == "boolean" and source.lazy == false)
            or (type(source.lazy) == "function" and source.lazy() == false)
            or (
                source.lazy ~= true
                and source.cmd == nil
                and source.event == nil
                and source.ft == nil
                and source.keys == nil
            )
        then
            load_functions[name] = load_function
            local ok, err = M.load(name)
            if not ok then
                notify_load_error(name, err)
            end
            if state.profile.plugins_trigger[name] == nil then
                state.profile.plugins_trigger[name] = { type = "init" }
            end
            return
        end

        if source.event ~= nil then
            ---@diagnostic disable: assign-type-mismatch, param-type-mismatch
            local events = source.event
            if type(source.event) == "string" then
                events = { source.event }
            end
            for _, event in ipairs(events) do
                if event_load[event] == nil then
                    event_load[event] = {}
                end
                event_load[event][#event_load[event] + 1] = name
            end
        end

        if source.ft ~= nil then
            ---@diagnostic disable: assign-type-mismatch, param-type-mismatch
            local fts = source.ft
            if type(source.ft) == "string" then
                fts = { source.ft }
            end
            for _, ft in ipairs(fts) do
                if ft_load[ft] == nil then
                    ft_load[ft] = {}
                end
                ft_load[ft][#ft_load[ft] + 1] = name
            end
        end

        if type(source.keys) == "table" then
            local keymap_group = {}
            for _, keymap in ipairs(source.keys) do
                local lhs = keymap[1]
                local rhs = keymap[2]
                local mode = keymap.mode or "n"
                local opts = {}
                for k, v in pairs(keymap) do
                    if type(k) ~= "number" and k ~= "mode" and k ~= "ft" then
                        opts[k] = v
                    end
                end
                if keymap.ft ~= nil then
                    keymap_group[#keymap_group + 1] = function()
                        vim.api.nvim_create_autocmd("FileType", {
                            pattern = keymap.ft,
                            callback = function()
                                vim.keymap.set(
                                    mode,
                                    lhs,
                                    rhs,
                                    vim.tbl_extend("force", { buffer = vim.fn.bufnr() }, opts)
                                )
                            end,
                        })
                    end
                else
                    keymap_group[#keymap_group + 1] = function()
                        vim.keymap.set(mode, lhs, rhs, opts)
                    end
                end
                vim.keymap.set(mode, lhs, function()
                    local ft = vim.bo.filetype
                    if
                        keymap.ft == nil
                        or ft == keymap.ft
                        or (type(keymap.ft) == "table" and vim.list_contains(keymap.ft, ft))
                    then
                        local ok, err = M.load(name)
                        if not ok then
                            notify_load_error(name, err)
                            return
                        end
                        if state.profile.plugins_trigger[name] == nil then
                            state.profile.plugins_trigger[name] = { type = "keys", value = lhs }
                        end
                        vim.api.nvim_exec_autocmds("FileType", { pattern = ft })
                        local keys = vim.api.nvim_replace_termcodes(lhs, true, true, true)
                        vim.api.nvim_feedkeys(keys, "m", false)
                    end
                end, opts)
            end

            local _old_load_function = load_function
            load_function = function()
                _old_load_function()
                for _, cb in ipairs(keymap_group) do
                    cb()
                end
            end
        end

        if source.cmd ~= nil then
            ---@diagnostic disable: assign-type-mismatch, param-type-mismatch
            local cmds = source.cmd
            if type(source.cmd) == "string" then
                cmds = { source.cmd }
            end

            for _, cmd in ipairs(cmds) do
                vim.api.nvim_create_user_command(cmd, function(event)
                    local command = {
                        cmd = cmd,
                        bang = event.bang or nil,
                        mods = event.smods,
                        args = event.fargs,
                        count = event.count >= 0 and event.range == 0 and event.count or nil,
                    }

                    if event.range == 1 then
                        command.range = { event.line1 }
                    elseif event.range == 2 then
                        command.range = { event.line1, event.line2 }
                    end

                    local ok, err = M.load(name)
                    if not ok then
                        notify_load_error(name, err)
                        return
                    end
                    if state.profile.plugins_trigger[name] == nil then
                        state.profile.plugins_trigger[name] = { type = "cmd", value = cmd }
                    end

                    local info = vim.api.nvim_get_commands({})[cmd] or vim.api.nvim_buf_get_commands(0, {})[cmd]
                    if not info then
                        return
                    end

                    command.nargs = info.nargs
                    if event.args and event.args ~= "" and info.nargs and info.nargs:find("[1?]") then
                        command.args = { event.args }
                    end
                    vim.cmd(command)
                end, {
                    bang = true,
                    range = true,
                    nargs = "*",
                    complete = function(_, line)
                        local loaded, err = M.load(name)
                        if not loaded then
                            notify_load_error(name, err)
                            return {}
                        end
                        if state.profile.plugins_trigger[name] == nil then
                            state.profile.plugins_trigger[name] = { type = "cmd", value = cmd }
                        end
                        return vim.fn.getcompletion(line, "cmdline")
                    end,
                })

                local _old_load_function = load_function
                load_function = function()
                    pcall(vim.api.nvim_del_user_command, cmd)
                    _old_load_function()
                end
            end
        end

        load_functions[name] = load_function
    end,
})

for event, plugins in pairs(event_load) do
    local _original_event_name = event
    if vim.startswith(event, "User ") then
        local suffix = string.sub(event, 6)
        if suffix == "VeryLazy" or vim.startswith(suffix, "Vellum") then
            _original_event_name = suffix
        end
    end
    local opts = {
        once = true,
        group = augroup,
        callback = function()
            for _, name in ipairs(plugins) do
                if type(load_functions[name]) == "function" then
                    local ok, err = M.load(name)
                    if not ok then
                        notify_load_error(name, err)
                    end
                    if state.profile.plugins_trigger[name] == nil then
                        state.profile.plugins_trigger[name] = { type = "event", value = _original_event_name }
                    end
                end
            end
        end,
    }

    ---@diagnostic disable: assign-type-mismatch, param-type-mismatch
    if event == "VeryLazy" or vim.startswith(event, "Vellum") then
        opts.pattern = event
        event = "User"
    else
        local pos = string.find(event, " ")
        if pos ~= nil then
            opts.pattern = string.sub(event, pos + 1)
            event = string.sub(event, 1, pos - 1)
        end
    end
    vim.api.nvim_create_autocmd(event, opts)
end

for ft, plugins in pairs(ft_load) do
    local opts = {
        once = true,
        group = augroup,
        pattern = ft,
        callback = function()
            for _, name in ipairs(plugins) do
                if type(load_functions[name]) == "function" then
                    local ok, err = M.load(name)
                    if not ok then
                        notify_load_error(name, err)
                    end
                    if state.profile.plugins_trigger[name] == nil then
                        state.profile.plugins_trigger[name] = { type = "ft", value = vim.bo.filetype }
                    end
                end
            end
        end,
    }
    vim.api.nvim_create_autocmd("FileType", opts)
end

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

local function startup_colorscheme()
    local pattern = "VellumAfter transparent"
    local transparent = state.plugins.transparent
    if is_vscode or (transparent and transparent.enabled == false) then
        pattern = "VeryLazy"
    end

    vim.api.nvim_create_autocmd("User", {
        once = true,
        pattern = pattern,
        callback = function()
            if is_vscode then
                vim.api.nvim_exec_autocmds("User", { pattern = "VellumAfter colorscheme" })
                return
            end

            if not state.colorscheme then
                state.colorscheme = config.colorscheme

                local cache = vim.fs.joinpath(vim.fn.stdpath("data"), "colorscheme")
                if vim.uv.fs_stat(cache) then
                    local file = io.open(cache, "r")
                    if file then
                        state.colorscheme = file:read("*a")
                        file:close()
                    end
                end
            end

            if not state.colorschemes[state.colorscheme] then
                vim.notify(
                    state.colorscheme .. " is not a valid colorscheme; falling back to " .. config.colorscheme,
                    vim.log.levels.WARN
                )
                state.colorscheme = config.colorscheme
            end

            require("vellum.plugins.utils").colorscheme(state.colorscheme, false)
        end,
    })
end

startup_colorscheme()

require("vellum.plugins.check")
require("vellum.plugins.lifecycle")
require("vellum.plugins.profile")

return M
