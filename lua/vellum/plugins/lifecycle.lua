local config = require("vellum.config")
local state = require("vellum.state")
local utils = require("vellum.core.utils")
local version = require("vellum.version")

local M = {}

--- Names passed to `vim.pack.update()`: every enabled plugin plus Vellum itself
--- when it is installed by `vim.pack`.
---@return string[]
function M.plugin_names()
    local names = {}
    for name, plugin_state in pairs(state.profile.plugins) do
        if plugin_state ~= "disabled" then
            names[#names + 1] = name
        end
    end

    local vellum_name = version.pack_name()
    if vellum_name ~= nil and not vim.tbl_contains(names, vellum_name) then
        names[#names + 1] = vellum_name
    end

    table.sort(names)
    return names
end

--- Plugins installed under `vim.pack` that are not part of the current
--- configuration and not active in this session.
---@return { name: string, path: string }[]
function M.orphans()
    local ok, installed = pcall(vim.pack.get)
    if not ok then
        return {}
    end

    local managed = {}
    for name in pairs(state.profile.plugins) do
        managed[name] = true
    end

    local vellum_name = version.pack_name()
    local orphans = {}
    for _, plugin in ipairs(installed) do
        local name = plugin.spec.name
        if name ~= vellum_name and name ~= "vellum.nvim" and not managed[name] and not plugin.active then
            orphans[#orphans + 1] = { name = name, path = plugin.path }
        end
    end

    table.sort(orphans, function(a, b)
        return a.name < b.name
    end)
    return orphans
end

---@param orphans { name: string, path: string }[]
function M.show_orphans(orphans)
    local lines = {
        "Vellum Clean",
        "",
        ("%d installed plugin(s) are not part of the configuration:"):format(#orphans),
        "",
    }

    for _, orphan in ipairs(orphans) do
        lines[#lines + 1] = ("  %s"):format(orphan.name)
        lines[#lines + 1] = ("    %s"):format(orphan.path)
    end

    lines[#lines + 1] = ""
    lines[#lines + 1] = "Run :VellumClean! to remove all of them, or"
    lines[#lines + 1] = "run :VellumClean <name> ... to remove specific plugins."

    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

    local win = utils.centered_float({
        buf = buf,
        width = math.min(100, math.max(40, vim.fn.winwidth(0) - 4)),
        height = math.floor(vim.fn.winheight(0) * 0.7),
        title = "Vellum Clean",
    })

    utils.config_window(win, buf)
end

---@param orphans { name: string, path: string }[]
---@return boolean
function M.confirm_clean(orphans)
    local message = ("Remove %d plugin(s)?\n%s"):format(
        #orphans,
        table.concat(
            vim.tbl_map(function(orphan)
                return orphan.name
            end, orphans),
            ", "
        )
    )
    return vim.fn.confirm(message, "&No\n&Yes", 2) == 2
end

---@param orphans { name: string, path: string }[]
---@param opts { confirm: boolean? }?
---@return boolean ok
function M.clean(orphans, opts)
    opts = opts or {}
    if #orphans == 0 then
        vim.notify("Vellum: nothing to clean", vim.log.levels.INFO)
        return true
    end

    if opts.confirm ~= false and not M.confirm_clean(orphans) then
        vim.notify("Vellum: clean cancelled", vim.log.levels.INFO)
        return false
    end

    local names = vim.tbl_map(function(orphan)
        return orphan.name
    end, orphans)

    local ok, err = pcall(vim.pack.del, names)
    if not ok then
        vim.notify(("Vellum: failed to remove plugins: %s"):format(err), vim.log.levels.ERROR)
        return false
    end

    vim.notify(("Vellum: removed %d plugin(s); restart Neovim to finish"):format(#names), vim.log.levels.INFO)
    return true
end

--- Load a plugin through the Vellum loader when it is still lazy.
---@param name string
---@return boolean ok
---@return string|nil err
local function ensure_plugin(name)
    if state.profile.plugins[name] == "loaded" then
        return true
    end

    local pack = require("vellum.plugins.pack")
    if not pack.is_registered(name) then
        return false, ("%s is not registered with the Vellum loader"):format(name)
    end

    return pack.load(name)
end

---@param package string
---@return string
local function mason_package_name(package)
    return config.mason_aliases[package] or package
end

function M.sync_mason()
    local was_loaded = state.profile.plugins.mason == "loaded"
    local ok, err = ensure_plugin("mason")
    if not ok then
        vim.notify(("Vellum: Mason sync skipped: %s"):format(err), vim.log.levels.WARN)
        return
    end

    if not was_loaded then
        vim.notify("Vellum: Mason loaded; enabled packages are being synchronized.", vim.log.levels.INFO)
        return
    end

    local registry_ok, registry = pcall(require, "mason-registry")
    if not registry_ok then
        vim.notify("Vellum: mason-registry is unavailable; run :Mason manually.", vim.log.levels.WARN)
        return
    end

    if #registry.get_all_package_names() == 0 then
        registry.refresh()
    end

    local packages = {}
    for name, spec in pairs(state.lsp) do
        if type(spec) == "table" and spec.enabled == true then
            packages[name] = true
            local formatters = spec.formatter
            if type(formatters) == "string" then
                formatters = { formatters }
            end
            for _, formatter in ipairs(formatters or {}) do
                packages[formatter] = true
            end
        end
    end

    local installed = registry.get_installed_package_names()
    local installed_set = {}
    for _, name in ipairs(installed) do
        installed_set[name] = true
    end

    local missing = {}
    for package in pairs(packages) do
        local package_name = mason_package_name(package)
        if not installed_set[package_name] then
            local package_ok, handle = pcall(registry.get_package, package_name)
            if package_ok then
                local install_ok, install_err = pcall(handle.install, handle)
                if install_ok then
                    missing[#missing + 1] = package_name
                else
                    vim.notify(
                        ("Vellum: could not install %s: %s"):format(package_name, install_err),
                        vim.log.levels.WARN
                    )
                end
            end
        end
    end

    table.sort(missing)
    if #missing == 0 then
        vim.notify("Vellum: Mason packages are up to date.", vim.log.levels.INFO)
    else
        vim.notify(
            ("Vellum: Mason is installing %d package(s): %s"):format(#missing, table.concat(missing, ", ")),
            vim.log.levels.INFO
        )
    end
end

function M.sync_parsers()
    local was_loaded = state.profile.plugins.treesitter == "loaded"
    local ok, err = ensure_plugin("treesitter")
    if not ok then
        vim.notify(("Vellum: parser sync skipped: %s"):format(err), vim.log.levels.WARN)
        return
    end

    if not was_loaded then
        vim.notify("Vellum: treesitter loaded; missing parsers are being installed.", vim.log.levels.INFO)
        return
    end

    local treesitter_ok, treesitter = pcall(require, "nvim-treesitter")
    if not treesitter_ok then
        vim.notify("Vellum: nvim-treesitter is unavailable; install parsers manually.", vim.log.levels.WARN)
        return
    end

    local missing = {}
    for _, parser in ipairs(config.treesitter_parsers or {}) do
        local has_parser = pcall(vim.treesitter.language.inspect, parser)
        if not has_parser then
            missing[#missing + 1] = parser
        end
    end

    if #missing == 0 then
        vim.notify("Vellum: treesitter parsers are up to date.", vim.log.levels.INFO)
        return
    end

    for _, parser in ipairs(missing) do
        local install_ok, install_err = pcall(treesitter.install, parser)
        if not install_ok then
            vim.notify(("Vellum: could not install parser %s: %s"):format(parser, install_err), vim.log.levels.WARN)
        end
    end

    vim.notify(
        ("Vellum: installing %d parser(s): %s"):format(#missing, table.concat(missing, ", ")),
        vim.log.levels.INFO
    )
end

function M.sync()
    M.sync_mason()
    M.sync_parsers()
end

--- Run Mason and parser synchronization after the user accepts the
--- `vim.pack.update()` confirmation buffer.
local function install_post_update_hook()
    local augroup = vim.api.nvim_create_augroup("VellumUpdate", { clear = true })

    vim.api.nvim_create_autocmd("FileType", {
        group = augroup,
        pattern = "nvim-pack",
        callback = function(event)
            vim.api.nvim_create_autocmd("BufWriteCmd", {
                group = augroup,
                buffer = event.buf,
                once = true,
                callback = function()
                    vim.schedule(function()
                        vim.api.nvim_create_augroup("VellumUpdate", { clear = true })
                        M.sync()
                    end)
                end,
            })
        end,
    })
end

--- The report buffer `vim.pack.update()` opens when it does not apply the
--- update immediately.
---@return integer|nil
local function confirmation_buffer()
    for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
        if vim.startswith(vim.api.nvim_buf_get_name(bufnr), "nvim-pack://confirm#") then
            return bufnr
        end
    end
end

---@param opts { force: boolean?, plugins_only: boolean? }?
function M.update(opts)
    opts = opts or {}
    local names = M.plugin_names()
    if #names == 0 then
        vim.notify("Vellum: no managed plugins to update", vim.log.levels.WARN)
        return
    end

    if not opts.plugins_only then
        install_post_update_hook()
    end

    local ok, err = pcall(vim.pack.update, names, { force = opts.force == true })
    if not ok then
        vim.notify(("Vellum: update failed: %s"):format(err), vim.log.levels.ERROR)
        return
    end

    if opts.force then
        if not opts.plugins_only then
            M.sync()
        end
        return
    end

    if confirmation_buffer() ~= nil then
        vim.notify("Vellum: vim.pack report opened; :write applies the update, :quit cancels", vim.log.levels.INFO)
    end
end

vim.api.nvim_create_user_command("VellumUpdate", function(args)
    local action = args.args ~= "" and args.args or "all"

    if action == "all" then
        M.update({ force = args.bang })
    elseif action == "plugins" then
        M.update({ force = args.bang, plugins_only = true })
    elseif action == "mason" then
        M.sync_mason()
    elseif action == "parsers" then
        M.sync_parsers()
    elseif action == "sync" then
        M.sync()
    else
        vim.notify(
            ("Vellum: unknown update target %q; use all, plugins, mason, parsers, or sync"):format(action),
            vim.log.levels.WARN
        )
    end
end, {
    nargs = "?",
    bang = true,
    complete = function()
        return { "all", "plugins", "mason", "parsers", "sync" }
    end,
})

vim.api.nvim_create_user_command("VellumBuild", function(args)
    local pack = require("vellum.plugins.pack")
    local names = args.fargs
    if #names == 0 then
        names = pack.build_names()
        if #names == 0 then
            vim.notify("Vellum: no enabled plugin declares a build step", vim.log.levels.WARN)
            return
        end
    end

    for _, name in ipairs(names) do
        local ok, err = pack.build(name)
        if not ok and err ~= nil then
            vim.notify("Vellum: " .. err, vim.log.levels.WARN)
        end
    end
end, {
    nargs = "*",
    complete = function()
        return require("vellum.plugins.pack").build_names()
    end,
})

vim.api.nvim_create_user_command("VellumClean", function(args)
    local orphans = M.orphans()

    if #args.fargs > 0 then
        local selected = {}
        local by_name = {}
        for _, orphan in ipairs(orphans) do
            by_name[orphan.name] = orphan
        end
        for _, name in ipairs(args.fargs) do
            if by_name[name] == nil then
                vim.notify(("Vellum: %s is not an orphaned plugin"):format(name), vim.log.levels.WARN)
                return
            end
            selected[#selected + 1] = by_name[name]
        end
        orphans = selected
    end

    if #orphans == 0 then
        vim.notify("Vellum: no orphaned plugins found", vim.log.levels.INFO)
        return
    end

    if not args.bang then
        M.show_orphans(orphans)
        return
    end

    M.clean(orphans)
end, {
    nargs = "*",
    bang = true,
    complete = function()
        local names = vim.tbl_map(function(orphan)
            return orphan.name
        end, M.orphans())
        table.sort(names)
        return names
    end,
})

return M
