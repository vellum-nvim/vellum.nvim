local state = require("vellum.state")
local utils = require("vellum.core.utils")

---@return { name: string, path: string }[]
local function installed_plugins()
    local result = {}
    local ok, plugins = pcall(vim.pack.get)
    if ok then
        for _, plugin in ipairs(plugins) do
            local path = plugin.path
            if path ~= nil and vim.uv.fs_stat(path) then
                result[#result + 1] = { name = plugin.spec.name, path = path }
            end
        end
    else
        local plugins_path = vim.fs.joinpath(vim.fn.stdpath("data"), "site", "pack", "core", "opt")
        local dir = vim.uv.fs_scandir(plugins_path)
        if dir == nil then
            return result
        end

        while true do
            local item, item_type = vim.uv.fs_scandir_next(dir)
            if item == nil then
                break
            end
            if item_type == "directory" and item ~= "readme" then
                result[#result + 1] = { name = item, path = vim.fs.joinpath(plugins_path, item) }
            end
        end
    end

    table.sort(result, function(a, b)
        return a.name < b.name
    end)
    return result
end

local function profile()
    local buf = vim.api.nvim_create_buf(false, true)
    local ns_id = vim.api.nvim_create_namespace("vellum-profile")
    local render_pending = false

    local function create_window()
        local win = utils.centered_float({
            buf = buf,
            width = 90,
            height = math.floor(vim.fn.winheight(0) * 0.75),
            row = 8,
            title = "Vellum Startup Profile",
        })

        utils.config_window(win, buf)

        vim.api.nvim_create_autocmd("WinClosed", {
            once = true,
            pattern = tostring(win),
            callback = function()
                pcall(vim.cmd, "bdelete " .. buf)
            end,
        })
    end

    local function modify_buf()
        if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_buf_is_loaded(buf) then
            return
        end

        local dependencies = state.profile.dependencies or {}
        local total_plugins = 0
        local loaded_plugins = {}
        local not_loaded_plugins = {}
        local disabled_plugins = {}
        local failed_plugins = {}
        for plugin, plugin_state in pairs(state.profile.plugins) do
            if not dependencies[plugin] then
                total_plugins = total_plugins + 1
                if plugin_state == "disabled" then
                    disabled_plugins[#disabled_plugins + 1] = plugin
                elseif plugin_state == "loaded" then
                    loaded_plugins[#loaded_plugins + 1] = plugin
                elseif plugin_state == "failed" then
                    failed_plugins[#failed_plugins + 1] = plugin
                else
                    not_loaded_plugins[#not_loaded_plugins + 1] = plugin
                end
            end
        end
        table.sort(loaded_plugins)
        table.sort(not_loaded_plugins)
        table.sort(disabled_plugins)
        table.sort(failed_plugins)

        ---@type table
        local content = {
            {
                "Startup Time: ",
                {
                    tostring(math.floor((state.profile.startup_time or 0) / 1e4 + 0.5) / 100) .. " ms",
                    hl = "RainbowDelimiterViolet",
                },
            },
            { "Total plugins ", { "(" .. tostring(total_plugins) .. ")", hl = "RainbowDelimiterCyan" } },
            "",
            { "Plugins loaded ", { "(" .. tostring(#loaded_plugins) .. ")", hl = "RainbowDelimiterCyan" } },
        }

        local function stale_state(plugin)
            local stale_days = state.profile.plugins_state[plugin]
            if stale_days == nil then
                return nil
            end

            local hl = "RainbowDelimiterCyan"
            if stale_days > 30 and stale_days <= 365 then
                hl = "RainbowDelimiterYellow"
            elseif stale_days > 365 then
                hl = "RainbowDelimiterRed"
            end
            return { "    last updated " .. stale_days .. " days ago", hl = hl }
        end

        for _, plugin in ipairs(loaded_plugins) do
            local trigger_display
            ---@type table?
            local trigger = state.profile.plugins_trigger[plugin]
            if trigger ~= nil then
                if trigger.type == "init" then
                    trigger_display = { "  init", hl = "RainbowDelimiterCyan" }
                elseif trigger.type == "dependency" then
                    trigger_display = { "  " .. trigger.value, hl = "RainbowDelimiterYellow" }
                elseif trigger.type == "event" then
                    trigger_display = { "  " .. trigger.value, hl = "RainbowDelimiterGreen" }
                elseif trigger.type == "ft" then
                    trigger_display = { "  " .. trigger.value, hl = "RainbowDelimiterBlue" }
                elseif trigger.type == "keys" then
                    trigger_display = { " 󰌌 " .. trigger.value, hl = "RainbowDelimiterViolet" }
                elseif trigger.type == "cmd" then
                    trigger_display = { " 󰘳 " .. trigger.value, hl = "RainbowDelimiterOrange" }
                elseif trigger.type == "colorscheme" then
                    trigger_display = { "  colorscheme", hl = "RainbowDelimiterRed" }
                end
            end

            local line = { { "  ", hl = "RainbowDelimiterBlue" }, plugin, trigger_display }
            local filler_length = 60 - vim.fn.strdisplaywidth(line[1][1]) - vim.fn.strdisplaywidth(plugin)
            if trigger_display ~= nil then
                filler_length = filler_length - vim.fn.strdisplaywidth(trigger_display[1])
            end
            line[#line + 1] = string.rep(" ", math.max(0, filler_length))
            local plugin_state = stale_state(plugin)
            if plugin_state ~= nil then
                line[#line + 1] = plugin_state
            end
            content[#content + 1] = line
        end
        content[#content + 1] = ""

        content[#content + 1] =
            { "Plugins not loaded ", { "(" .. tostring(#not_loaded_plugins) .. ")", hl = "RainbowDelimiterCyan" } }
        for _, plugin in ipairs(not_loaded_plugins) do
            local line = { { "  ", hl = "RainbowDelimiterBlue" }, plugin }
            local filler_length = 60 - vim.fn.strdisplaywidth(line[1][1]) - vim.fn.strdisplaywidth(plugin)
            line[#line + 1] = string.rep(" ", math.max(0, filler_length))
            local plugin_state = stale_state(plugin)
            if plugin_state ~= nil then
                line[#line + 1] = plugin_state
            end
            content[#content + 1] = line
        end
        content[#content + 1] = ""

        content[#content + 1] =
            { "Disabled plugins ", { "(" .. tostring(#disabled_plugins) .. ")", hl = "RainbowDelimiterCyan" } }
        for _, plugin in ipairs(disabled_plugins) do
            content[#content + 1] = { { "  ", hl = "RainbowDelimiterRed" }, plugin }
        end

        content[#content + 1] = ""
        content[#content + 1] =
            { "Failed plugins ", { "(" .. tostring(#failed_plugins) .. ")", hl = "RainbowDelimiterCyan" } }
        for _, plugin in ipairs(failed_plugins) do
            content[#content + 1] = { { "  ", hl = "RainbowDelimiterRed" }, plugin }
            local err = state.profile.errors[plugin]
            if err ~= nil then
                local detail = vim.split(err, "\n", { plain = true })
                for index = 1, math.min(#detail, 6) do
                    content[#content + 1] = "      " .. detail[index]
                end
            end
        end

        local _content = {}
        local hl = {}
        for row, line in ipairs(content) do
            if type(line) == "string" then
                _content[#_content + 1] = line
            elseif type(line) == "table" then
                local _line = ""
                for _, part in ipairs(line) do
                    if type(part) == "string" then
                        _line = _line .. part
                    elseif type(part) == "table" then
                        hl[#hl + 1] = { line = row - 1, from = #_line, to = #_line + #part[1], hl = part.hl }
                        _line = _line .. part[1]
                    end
                end
                _content[#_content + 1] = _line
            end
        end

        vim.api.nvim_set_option_value("modifiable", true, { buf = buf })
        vim.api.nvim_buf_set_lines(buf, 0, -1, false, _content)
        vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)
        for _, part in ipairs(hl) do
            vim.hl.range(buf, ns_id, part.hl, { part.line, part.from }, { part.line, part.to }, {})
        end
        vim.api.nvim_set_option_value("modifiable", false, { buf = buf })
    end

    local function queue_render()
        if render_pending then
            return
        end
        render_pending = true
        vim.schedule(function()
            render_pending = false
            modify_buf()
        end)
    end

    state.profile.plugins_state = {}

    create_window()
    modify_buf()

    for _, plugin in ipairs(installed_plugins()) do
        if not vim.uv.fs_stat(vim.fs.joinpath(plugin.path, ".git")) then
            goto continue
        end

        vim.system(
            { "git", "log", "-1", "--format=%cd", "--date=short" },
            { cwd = plugin.path, text = true },
            function(obj)
                vim.schedule(function()
                    if obj.code ~= 0 then
                        return
                    end

                    local date = vim.trim(obj.stdout or "")
                    local year, month, day = date:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)")
                    if year == nil then
                        return
                    end

                    local last_update_timestamp = os.time({
                        year = tonumber(year),
                        month = tonumber(month),
                        day = tonumber(day),
                        hour = 12,
                    })
                    if last_update_timestamp == nil then
                        return
                    end

                    local stale_days = math.max(0, math.floor((os.time() - last_update_timestamp) / 86400))
                    state.profile.plugins_state[plugin.name] = stale_days
                    queue_render()
                end)
            end
        )
        ::continue::
    end
end

vim.api.nvim_create_user_command("VellumProfile", profile, { nargs = 0 })
