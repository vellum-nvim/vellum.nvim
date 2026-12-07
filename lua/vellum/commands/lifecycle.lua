--- Lifecycle commands: update, build, clean, check, and profile.
local config = require("vellum.config")
local float = require("vellum.ui.float")
local loader = require("vellum.loader")
local state = require("vellum.state")
local utils = require("vellum.core.utils")
local version = require("vellum.version")

local M = {}

local registered = false

--- Pack names passed to `vim.pack.update()`: every managed plugin plus Vellum
--- itself when it is installed by `vim.pack`.
---@return string[]
function M.plugin_names()
    local names = loader.pack_names()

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

    local managed = loader.managed_packs()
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
---@return integer buf
---@return integer win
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

    return float.show({
        title = "Vellum Clean",
        lines = lines,
        width = math.min(100, math.max(40, vim.fn.winwidth(0) - 4)),
        height = math.floor(vim.fn.winheight(0) * 0.7),
    })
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

function M.sync_mason()
    local was_loaded = state.profile.plugins.mason == "loaded"
    local ok, err = loader.load("mason")
    if not ok then
        vim.notify(("Vellum: Mason sync skipped: %s"):format(err or "unknown error"), vim.log.levels.WARN)
        return
    end

    if not was_loaded then
        vim.notify("Vellum: Mason loaded; enabled packages are being synchronized.", vim.log.levels.INFO)
        return
    end

    local missing, sync_err = require("vellum.lsp.mason").sync()
    if missing == nil then
        vim.notify(("Vellum: %s"):format(sync_err or "Mason sync failed"), vim.log.levels.WARN)
        return
    end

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
    local ok, err = loader.load("treesitter")
    if not ok then
        vim.notify(("Vellum: parser sync skipped: %s"):format(err or "unknown error"), vim.log.levels.WARN)
        return
    end

    if not was_loaded then
        vim.notify("Vellum: treesitter loaded; missing parsers are being installed.", vim.log.levels.INFO)
        return
    end

    local runtime = require("vellum.plugins.runtime.treesitter")
    local missing = runtime.missing(config.treesitter_parsers)
    if #missing == 0 then
        vim.notify("Vellum: treesitter parsers are up to date.", vim.log.levels.INFO)
        return
    end

    runtime.install(missing)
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

---@class vellum.CheckFailure
---@field name string
---@field error string

---@class vellum.CheckResult
---@field passed string[]
---@field failed vellum.CheckFailure[]
---@field skipped { name: string, reason: string }[]

--- Load every plugin that has not been loaded yet and collect failures.
--- Plugins without a loader entry (dependencies and plugins managed outside
--- Vellum) are reported as skipped.
---@return vellum.CheckResult
function M.check()
    local result = { passed = {}, failed = {}, skipped = {} }
    local dependencies = state.profile.dependencies or {}
    local names = vim.tbl_keys(state.profile.plugins)
    table.sort(names)

    for _, name in ipairs(names) do
        local plugin_state = state.profile.plugins[name]

        if dependencies[name] then
            result.skipped[#result.skipped + 1] = { name = name, reason = "dependency" }
        elseif plugin_state == "loaded" then
            result.passed[#result.passed + 1] = name
        elseif plugin_state == "failed" then
            result.failed[#result.failed + 1] = {
                name = name,
                error = state.profile.errors[name] or "unknown error",
            }
        elseif not loader.is_configured(name) then
            result.skipped[#result.skipped + 1] = { name = name, reason = "not managed by the Vellum loader" }
        elseif not loader.is_registered(name) then
            result.skipped[#result.skipped + 1] = { name = name, reason = "not installed" }
        else
            local ok, err = loader.load(name)
            if ok then
                result.passed[#result.passed + 1] = name
            else
                result.failed[#result.failed + 1] = { name = name, error = err or "unknown error" }
            end
        end
    end

    -- A check loads plugins in one pass, but some plugins only become
    -- configurable after another plugin has loaded. Retry failures once after
    -- every other plugin has had a chance to load.
    if #result.failed > 0 then
        local failed = result.failed
        result.failed = {}
        for _, failure in ipairs(failed) do
            local ok, err = loader.load(failure.name)
            if ok then
                result.passed[#result.passed + 1] = failure.name
            else
                result.failed[#result.failed + 1] = { name = failure.name, error = err or failure.error }
            end
        end
        table.sort(result.passed)
    end

    return result
end

---@param result vellum.CheckResult
---@return boolean
function M.check_passed(result)
    return #result.failed == 0
end

---@param result vellum.CheckResult
---@return string[]
function M.check_lines(result)
    local lines = {
        "Vellum Check",
        ("Neovim %s · Vellum %s"):format(utils.version, version.version),
        "",
        ("Result: %d passed, %d failed, %d skipped"):format(#result.passed, #result.failed, #result.skipped),
    }

    if #result.failed > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Failed"
        for _, failure in ipairs(result.failed) do
            lines[#lines + 1] = ("  %s"):format(failure.name)
            local detail = vim.split(failure.error, "\n", { plain = true })
            for index = 1, math.min(#detail, 12) do
                lines[#lines + 1] = ("    %s"):format(detail[index])
            end
            if #detail > 12 then
                lines[#lines + 1] = "    ..."
            end
        end
    end

    if #result.skipped > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Skipped"
        for _, item in ipairs(result.skipped) do
            lines[#lines + 1] = ("  %s (%s)"):format(item.name, item.reason)
        end
    end

    if #result.passed > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Passed"
        for _, name in ipairs(result.passed) do
            lines[#lines + 1] = "  " .. name
        end
    end

    return lines
end

---@param result vellum.CheckResult
---@return integer buf
---@return integer win
function M.show_check(result)
    return float.show({
        title = "Vellum Check",
        lines = M.check_lines(result),
        width = math.min(100, math.max(40, vim.fn.winwidth(0) - 4)),
        height = math.max(10, math.floor(vim.fn.winheight(0) * 0.8)),
    })
end

--- Register the lifecycle command set.
function M.register()
    if registered then
        return
    end
    registered = true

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
        local names = args.fargs
        if #names == 0 then
            names = loader.build_names()
            if #names == 0 then
                vim.notify("Vellum: no enabled plugin declares a build step", vim.log.levels.WARN)
                return
            end
        end

        for _, name in ipairs(names) do
            local ok, err = loader.build(name)
            if not ok and err ~= nil then
                vim.notify("Vellum: " .. err, vim.log.levels.WARN)
            end
        end
    end, {
        nargs = "*",
        complete = function()
            return loader.build_names()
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

    vim.api.nvim_create_user_command("VellumCheck", function()
        local result = M.check()
        M.show_check(result)

        if M.check_passed(result) then
            vim.notify(("Vellum check passed: %d plugins loaded"):format(#result.passed), vim.log.levels.INFO)
        else
            vim.notify(("Vellum check failed: %d plugin(s) did not load"):format(#result.failed), vim.log.levels.ERROR)
        end
    end, { nargs = 0 })

    vim.api.nvim_create_user_command("VellumProfile", function()
        require("vellum.ui.profile").show()
    end, { nargs = 0 })
end

return M
