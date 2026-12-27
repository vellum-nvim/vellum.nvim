--- Lazy triggers for the Vellum loader: event, filetype, key, and command.
--- The loader feeds each section here after `vim.pack.add()` confirms the
--- plugin is installed; `install()` then creates the autocommands.
local state = require("vellum.state")

local M = {}

---@class vellum.loader.Triggers
---@field group integer Autocommand group owned by the loader.
---@field load fun(section: string): boolean, string|nil
---@field notify_error fun(section: string, err: string)
---@field events table<string, string[]>
---@field fts table<string, string[]>
local Triggers = {}
Triggers.__index = Triggers

---@param value string|string[]
---@return string[]
local function as_list(value)
    if type(value) == "string" then
        return { value }
    end
    return value
end

---@param section string
---@param trigger { type: string, value: string? }
local function mark_trigger(section, trigger)
    if state.profile.plugins_trigger[section] == nil then
        state.profile.plugins_trigger[section] = trigger
    end
end

---@class vellum.loader.TriggerContext
---@field group integer
---@field load fun(section: string): boolean, string|nil
---@field notify_error fun(section: string, err: string)

--- Create a trigger registry for one loader registration.
---@param opts vellum.loader.TriggerContext
---@return vellum.loader.Triggers
function M.new(opts)
    return setmetatable({
        group = opts.group,
        load = opts.load,
        notify_error = opts.notify_error,
        events = {},
        fts = {},
    }, Triggers)
end

--- Install a filetype mapping for a `keys` entry.
---@param keymap table
---@param opts table<string, any>
local function set_filetype_mapping(keymap, opts)
    local lhs = keymap[1]
    local rhs = keymap[2]
    local mode = keymap.mode or "n"
    vim.api.nvim_create_autocmd("FileType", {
        pattern = keymap.ft,
        callback = function()
            vim.keymap.set(mode, lhs, rhs, vim.tbl_extend("force", { buf = vim.fn.bufnr() }, opts))
        end,
    })
end

--- Record a section's triggers and return the load function to register.
--- Key and command proxies are installed immediately; event and filetype
--- autocommands wait for `install()` so they can read the complete table.
---@param section string
---@param source table
---@param load_function fun()
---@return fun()
function Triggers:add(section, source, load_function)
    if source.event ~= nil then
        for _, event in ipairs(as_list(source.event)) do
            self.events[event] = self.events[event] or {}
            table.insert(self.events[event], section)
        end
    end

    if source.ft ~= nil then
        for _, ft in ipairs(as_list(source.ft)) do
            self.fts[ft] = self.fts[ft] or {}
            table.insert(self.fts[ft], section)
        end
    end

    if type(source.keys) == "table" then
        local mapped = {}
        for _, keymap in ipairs(source.keys) do
            local lhs = keymap[1]
            local rhs = keymap[2]
            local mode = keymap.mode or "n"
            local keymap_opts = {}
            for key, value in pairs(keymap) do
                if type(key) ~= "number" and key ~= "mode" and key ~= "ft" then
                    keymap_opts[key] = value
                end
            end

            if keymap.ft ~= nil then
                mapped[#mapped + 1] = function()
                    set_filetype_mapping(keymap, keymap_opts)
                end
            else
                mapped[#mapped + 1] = function()
                    vim.keymap.set(mode, lhs, rhs, keymap_opts)
                end
            end

            vim.keymap.set(mode, lhs, function()
                local ft = vim.bo.filetype
                if
                    keymap.ft == nil
                    or ft == keymap.ft
                    or (type(keymap.ft) == "table" and vim.list_contains(keymap.ft, ft))
                then
                    local ok, err = self.load(section)
                    if not ok then
                        self.notify_error(section, err or "unknown error")
                        return
                    end
                    mark_trigger(section, { type = "keys", value = lhs })
                    vim.api.nvim_exec_autocmds("FileType", { pattern = ft ~= "" and ft or "*" })
                    local keys = vim.api.nvim_replace_termcodes(lhs, true, true, true)
                    vim.api.nvim_feedkeys(keys, "m", false)
                end
            end, keymap_opts)
        end

        local previous = load_function
        load_function = function()
            previous()
            for _, callback in ipairs(mapped) do
                callback()
            end
        end
    end

    if source.cmd ~= nil then
        for _, cmd in ipairs(as_list(source.cmd)) do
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

                local ok, err = self.load(section)
                if not ok then
                    self.notify_error(section, err or "unknown error")
                    return
                end
                mark_trigger(section, { type = "cmd", value = cmd })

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
                    local loaded, err = self.load(section)
                    if not loaded then
                        self.notify_error(section, err or "unknown error")
                        return {}
                    end
                    mark_trigger(section, { type = "cmd", value = cmd })
                    return vim.fn.getcompletion(line, "cmdline")
                end,
            })

            local previous = load_function
            load_function = function()
                pcall(vim.api.nvim_del_user_command, cmd)
                previous()
            end
        end
    end

    return load_function
end

--- Create the event and filetype autocommands recorded by `add()`.
---@param load fun(section: string): boolean, string|nil
---@param notify_error fun(section: string, err: string)
function Triggers:install(load, notify_error)
    local function load_all(sections, trigger)
        for _, section in ipairs(sections) do
            local ok, err = load(section)
            if not ok then
                notify_error(section, err or "unknown error")
            end
            mark_trigger(section, trigger)
        end
    end

    local events = vim.tbl_keys(self.events)
    table.sort(events)
    for _, name in ipairs(events) do
        local event = name
        local event_name = event
        if vim.startswith(event, "User ") then
            local suffix = string.sub(event, 6)
            if suffix == "VeryLazy" or vim.startswith(suffix, "Vellum") then
                event_name = suffix
            end
        end

        local opts = {
            once = true,
            group = self.group,
            callback = function()
                load_all(self.events[name], { type = "event", value = event_name })
            end,
        }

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

    local fts = vim.tbl_keys(self.fts)
    table.sort(fts)
    for _, ft in ipairs(fts) do
        vim.api.nvim_create_autocmd("FileType", {
            once = true,
            group = self.group,
            pattern = ft,
            callback = function()
                load_all(self.fts[ft], { type = "ft", value = ft })
            end,
        })
    end
end

return M
