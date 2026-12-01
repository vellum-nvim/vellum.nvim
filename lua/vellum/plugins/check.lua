local state = require("vellum.state")
local utils = require("vellum.core.utils")
local version = require("vellum.version")

local M = {}

---@class vellum.CheckFailure
---@field name string
---@field error string

---@class vellum.CheckResult
---@field passed string[]
---@field failed vellum.CheckFailure[]
---@field skipped { name: string, reason: string }[]

--- Load every plugin that has not been loaded yet and collect failures.
--- Plugins without a loader entry (colorschemes, dependencies, and plugins
--- managed outside Vellum) are reported as skipped.
---@return vellum.CheckResult
function M.run()
    local pack = require("vellum.plugins.pack")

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
        elseif plugin_state == "disabled" then
            result.skipped[#result.skipped + 1] = { name = name, reason = "disabled" }
        elseif plugin_state == "failed" then
            result.failed[#result.failed + 1] = {
                name = name,
                error = state.profile.errors[name] or "unknown error",
            }
        elseif not pack.is_registered(name) then
            result.skipped[#result.skipped + 1] = { name = name, reason = "not managed by the Vellum loader" }
        else
            local ok, err = pack.load(name)
            if ok then
                result.passed[#result.passed + 1] = name
            else
                result.failed[#result.failed + 1] = { name = name, error = err or "unknown error" }
            end
        end
    end

    -- A check loads plugins in one pass, but some plugins only become
    -- configurable after another plugin has loaded (for example
    -- indent-blankline needs the treesitter highlight groups). Retry failures
    -- once after every other plugin has had a chance to load.
    if #result.failed > 0 then
        local failed = result.failed
        result.failed = {}
        for _, failure in ipairs(failed) do
            local ok, err = pack.load(failure.name)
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
function M.passed(result)
    return #result.failed == 0
end

---@param result vellum.CheckResult
---@return string[]
function M.lines(result)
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
function M.show(result)
    local lines = M.lines(result)
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

    local win = utils.centered_float({
        buf = buf,
        width = math.min(100, math.max(40, vim.fn.winwidth(0) - 4)),
        height = math.max(10, math.floor(vim.fn.winheight(0) * 0.8)),
        title = "Vellum Check",
    })

    utils.config_window(win, buf)
end

vim.api.nvim_create_user_command("VellumCheck", function()
    local result = M.run()
    M.show(result)

    if M.passed(result) then
        vim.notify(("Vellum check passed: %d plugins loaded"):format(#result.passed), vim.log.levels.INFO)
    else
        vim.notify(("Vellum check failed: %d plugin(s) did not load"):format(#result.failed), vim.log.levels.ERROR)
    end
end, { nargs = 0 })

return M
