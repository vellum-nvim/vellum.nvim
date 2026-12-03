local state = require("vellum.state")
local utils = require("vellum.core.utils")

local CACHE_VERSION = 2
local FAILURE_TTL = 86400
local MAX_JOBS = 4
local RENDER_DELAY_MS = 50
local SCAN_DELAY_MS = 50
local GIT_TIMEOUT_MS = 10000

local function pack_root()
    return vim.fs.normalize(vim.fs.joinpath(vim.fn.stdpath("data"), "site", "pack", "core", "opt"))
end

local function cache_path(root)
    local hash = vim.fn.sha256(root):sub(1, 16)
    return vim.fs.joinpath(vim.fn.stdpath("cache"), "vellum", "profile-" .. hash .. ".json")
end

local function empty_cache(root)
    return { version = CACHE_VERSION, root = root, plugins = {} }
end

local function load_cache(root)
    local ok, lines = pcall(vim.fn.readfile, cache_path(root))
    if not ok then
        return empty_cache(root)
    end

    local decoded_ok, data = pcall(vim.json.decode, table.concat(lines, "\n"))
    if
        not decoded_ok
        or type(data) ~= "table"
        or data.version ~= CACHE_VERSION
        or data.root ~= root
        or type(data.plugins) ~= "table"
    then
        return empty_cache(root)
    end

    for name, entry in pairs(data.plugins) do
        if type(name) ~= "string" or type(entry) ~= "table" then
            data.plugins[name] = nil
        else
            if type(entry.stamp) ~= "string" then
                entry.stamp = nil
            end
            if type(entry.date) ~= "string" then
                entry.date = nil
            end
            if type(entry.checked_at) ~= "number" then
                entry.checked_at = nil
            end
        end
    end

    return data
end

local function save_cache(root, cache)
    cache.version = CACHE_VERSION
    cache.root = root
    local encoded_ok, encoded = pcall(vim.json.encode, cache)
    if not encoded_ok then
        return false
    end

    local path = cache_path(root)
    pcall(vim.fn.mkdir, vim.fs.dirname(path), "p")
    local ok, result = pcall(vim.fn.writefile, { encoded }, path)

    return ok and result == 0
end

local function resolve_gitdir(plugin_path)
    local dotgit = vim.fs.joinpath(plugin_path, ".git")
    local stat = vim.uv.fs_stat(dotgit)
    if stat == nil then
        return nil
    end

    if stat.type == "directory" then
        return vim.fs.normalize(dotgit)
    end

    local ok, lines = pcall(vim.fn.readfile, dotgit)
    local line = ok and lines[1] or nil
    local target = line and line:match("^gitdir:%s*(.+)$")
    if target == nil then
        return nil
    end

    target = vim.trim(target)
    if target == "" then
        return nil
    end

    if target:match("^[/\\]") or target:match("^%a:[/\\]") then
        return vim.fs.normalize(target)
    end

    return vim.fs.normalize(vim.fs.joinpath(plugin_path, target))
end

local function git_stamp(gitdir)
    if gitdir == nil then
        return nil
    end

    local reflog = vim.uv.fs_stat(vim.fs.joinpath(gitdir, "logs", "HEAD"))
    if reflog ~= nil and type(reflog.mtime) == "table" then
        return string.format("log:%d:%d", reflog.mtime.sec, reflog.mtime.nsec or 0)
    end

    local head = vim.uv.fs_stat(vim.fs.joinpath(gitdir, "HEAD"))
    if head ~= nil and type(head.mtime) == "table" then
        return string.format("head:%d:%d", head.mtime.sec, head.mtime.nsec or 0)
    end

    return nil
end

local function days_since(date)
    if type(date) ~= "string" then
        return nil
    end

    local year, month, day = date:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if year == nil then
        return nil
    end

    local last_update_timestamp = os.time({
        year = tonumber(year),
        month = tonumber(month),
        day = tonumber(day),
        hour = 12,
    })
    if last_update_timestamp == nil then
        return nil
    end

    return math.max(0, math.floor((os.time() - last_update_timestamp) / 86400))
end

---@param root string
---@return table<string, string>
local function installed_paths(root)
    local result = {}
    local dir = vim.uv.fs_scandir(root)
    if dir == nil then
        return result
    end

    while true do
        local item, item_type = vim.uv.fs_scandir_next(dir)
        if item == nil then
            break
        end
        if item_type == "directory" and item ~= "readme" then
            result[item] = vim.fs.normalize(vim.fs.joinpath(root, item))
        end
    end

    return result
end

local function profile()
    local buf = vim.api.nvim_create_buf(false, true)
    local ns_id = vim.api.nvim_create_namespace("vellum-profile")
    local render_pending = false
    local pending = {}
    local scanning = false
    local wanted = {}
    local root = pack_root()
    local paths = {}
    local cache = empty_cache(root)

    local dependencies = state.profile.dependencies or {}
    for plugin, plugin_state in pairs(state.profile.plugins) do
        if not dependencies[plugin] and plugin_state ~= "disabled" and plugin_state ~= "failed" then
            wanted[plugin] = true
        end
    end

    if next(wanted) ~= nil then
        paths = installed_paths(root)
        cache = load_cache(root)
    end

    state.profile.plugins_state = {}
    for plugin in pairs(wanted) do
        local path = paths[plugin]
        local entry = path and cache.plugins[plugin]
        if entry and entry.date then
            local stale_days = days_since(entry.date)
            if stale_days ~= nil then
                state.profile.plugins_state[plugin] = stale_days
            end
        end
    end

    local function stale_state(plugin)
        local stale_days = state.profile.plugins_state[plugin]
        if stale_days == nil then
            if pending[plugin] then
                return { "    checking...", hl = "RainbowDelimiterCyan" }
            end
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

    local function modify_buf()
        if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_buf_is_loaded(buf) then
            return
        end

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
        vim.defer_fn(function()
            render_pending = false
            modify_buf()
        end, RENDER_DELAY_MS)
    end

    local function collect_jobs(force)
        local jobs = {}
        local now = os.time()
        for plugin in pairs(wanted) do
            local path = paths[plugin]
            if path ~= nil then
                local gitdir = resolve_gitdir(path)
                if gitdir ~= nil then
                    local stamp = git_stamp(gitdir) or "none"
                    local entry = cache.plugins[plugin]
                    local fresh = false
                    if entry ~= nil and entry.stamp == stamp then
                        if entry.date ~= nil and days_since(entry.date) ~= nil then
                            fresh = true
                        elseif
                            entry.date == nil
                            and entry.checked_at ~= nil
                            and now - entry.checked_at < FAILURE_TTL
                        then
                            fresh = true
                        end
                    end

                    if force or not fresh then
                        pending[plugin] = true
                        jobs[#jobs + 1] = { name = plugin, path = path, stamp = stamp }
                    end
                end
            end
        end
        return jobs
    end

    local function save_profile_cache()
        local data = empty_cache(root)
        for plugin in pairs(wanted) do
            if paths[plugin] ~= nil and cache.plugins[plugin] ~= nil then
                data.plugins[plugin] = cache.plugins[plugin]
            end
        end
        save_cache(root, data)
    end

    local function run_jobs(jobs)
        local scan = { jobs = jobs, active = 0, finished = false }

        local function finish()
            if scan.finished then
                return
            end
            scan.finished = true
            scanning = false
            save_profile_cache()
            queue_render()
        end

        local pump

        local function finish_job(job, date)
            pending[job.name] = nil
            local entry = { stamp = job.stamp }
            if date == nil then
                entry.checked_at = os.time()
            else
                entry.date = date
                local stale_days = days_since(date)
                if stale_days ~= nil then
                    state.profile.plugins_state[job.name] = stale_days
                end
            end
            cache.plugins[job.name] = entry
            scan.active = scan.active - 1
            queue_render()
            pump()
        end

        pump = function()
            while scan.active < MAX_JOBS and #scan.jobs > 0 do
                local job = table.remove(scan.jobs, 1)
                scan.active = scan.active + 1
                local ok = pcall(vim.system, {
                    "git",
                    "log",
                    "-1",
                    "--format=%cd",
                    "--date=short",
                }, {
                    cwd = job.path,
                    text = true,
                    timeout = GIT_TIMEOUT_MS,
                }, function(obj)
                    vim.schedule(function()
                        local date
                        if obj ~= nil and obj.code == 0 then
                            local value = vim.trim(obj.stdout or "")
                            date = value:match("^%d%d%d%d%-%d%d%-%d%d$")
                        end
                        finish_job(job, date)
                    end)
                end)

                if not ok then
                    finish_job(job, nil)
                end
            end

            if scan.active == 0 and #scan.jobs == 0 then
                finish()
            end
        end

        pump()
    end

    local function start_scan(jobs)
        if scanning or #jobs == 0 then
            return
        end

        scanning = true
        queue_render()
        vim.defer_fn(function()
            if not vim.api.nvim_buf_is_valid(buf) then
                scanning = false
                return
            end
            run_jobs(jobs)
        end, SCAN_DELAY_MS)
    end

    local function create_window()
        local win = utils.centered_float({
            buf = buf,
            width = 90,
            height = math.floor(vim.fn.winheight(0) * 0.75),
            row = 8,
            title = "Vellum Startup Profile",
        })

        utils.config_window(win, buf)

        vim.keymap.set("n", "r", function()
            if scanning then
                return
            end
            start_scan(collect_jobs(true))
        end, { buffer = buf, nowait = true, silent = true, desc = "Refresh plugin update dates" })

        vim.api.nvim_create_autocmd("WinClosed", {
            once = true,
            pattern = tostring(win),
            callback = function()
                pcall(vim.cmd, "bdelete " .. buf)
            end,
        })
    end

    local jobs = collect_jobs(false)

    create_window()
    modify_buf()

    start_scan(jobs)
end

vim.api.nvim_create_user_command("VellumProfile", profile, { nargs = 0 })
