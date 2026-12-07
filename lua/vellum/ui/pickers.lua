--- Telescope pickers for colorschemes and configuration files.
local state = require("vellum.state")
local theme = require("vellum.plugins.theme")
local utils = require("vellum.core.utils")

local M = {}

---@return { id: string, label: string }[]
local function colorscheme_entries()
    local result = {}
    for id, spec in utils.ordered_pair(state.colorschemes) do
        local label = spec.label or id
        if id == state.colorscheme then
            label = label .. " (current)"
        end
        result[#result + 1] = { id = id, label = label }
    end
    return result
end

--- Browse colorscheme variants with a live preview. Selecting one applies and
--- caches it; closing the picker restores the colorscheme that was active.
function M.select_colorscheme()
    local telescope_ok = pcall(require, "telescope")
    if not telescope_ok then
        return
    end

    local pickers = require("telescope.pickers")
    local finders = require("telescope.finders")
    local conf = require("telescope.config").values
    local actions = require("telescope.actions")
    local action_state = require("telescope.actions.state")

    local function picker(opts)
        opts = opts or {}
        local results = colorscheme_entries()

        pickers
            .new(opts, {
                prompt_title = "Colorschemes",
                finder = finders.new_table({
                    results = results,
                    entry_maker = function(entry)
                        return {
                            value = entry.id,
                            display = entry.label,
                            ordinal = entry.label,
                        }
                    end,
                }),
                sorter = conf.generic_sorter(opts),
                attach_mappings = function(prompt_bufnr, _)
                    local original_colorscheme = state.colorscheme
                    local should_restore_colorscheme = false

                    local function set_colorscheme_by_selection()
                        local selection = action_state.get_selected_entry()
                        if selection == nil then
                            return nil
                        end
                        theme.apply(selection.value)
                        return selection.value
                    end

                    require("telescope.actions.set").shift_selection:enhance({
                        post = function()
                            local colorscheme = set_colorscheme_by_selection()
                            if colorscheme ~= nil and colorscheme ~= original_colorscheme then
                                should_restore_colorscheme = true
                            end
                        end,
                    })

                    actions.close:enhance({
                        post = function()
                            if should_restore_colorscheme and original_colorscheme ~= nil then
                                theme.apply(original_colorscheme)
                            end
                        end,
                    })

                    actions.select_default:replace(function()
                        local colorscheme = set_colorscheme_by_selection()
                        if colorscheme == nil then
                            return
                        end

                        theme.cache(colorscheme)
                        should_restore_colorscheme = false
                        actions.close(prompt_bufnr)
                    end)
                    return true
                end,
            })
            :find()
    end

    picker()
end

---@return { root: string, label: string }[]
local function roots()
    local result = {
        { root = vim.fn.stdpath("config"), label = "config" },
    }

    local init = vim.api.nvim_get_runtime_file("lua/vellum/init.lua", false)[1]
    if init then
        local vellum_root = vim.fs.root(init, ".git") or vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(init)))
        result[#result + 1] = { root = vellum_root, label = "vellum" }
    end

    return result
end

--- Browse the configuration files of the active config and of Vellum.
function M.view_configuration()
    local telescope_ok = pcall(require, "telescope")
    if not telescope_ok then
        return
    end

    local pickers = require("telescope.pickers")
    local finders = require("telescope.finders")
    local conf = require("telescope.config").values
    local actions = require("telescope.actions")
    local action_state = require("telescope.actions.state")
    local previewers = require("telescope.previewers.buffer_previewer")

    local function picker(opts)
        opts = opts or {}
        local results = {}

        for _, item in ipairs(roots()) do
            local files = require("plenary.scandir").scan_dir(item.root, { hidden = true })
            for _, file in ipairs(files) do
                local relative = file:sub(#item.root + 2)
                if
                    not (
                        string.find(relative, "bin/")
                        or string.find(relative, ".git/")
                        or string.find(relative, "screenshots/")
                    )
                then
                    results[#results + 1] = {
                        label = item.label .. "/" .. relative,
                        path = file,
                    }
                end
            end
        end

        pickers
            .new(opts, {
                prompt_title = "Configuration Files",
                finder = finders.new_table({
                    results = results,
                    entry_maker = function(entry)
                        return {
                            value = entry,
                            display = entry.label,
                            ordinal = entry.label,
                            path = entry.path,
                        }
                    end,
                }),
                previewer = previewers.new_buffer_previewer({
                    title = "Configuration",
                    define_preview = function(self, entry)
                        local path = type(entry) == "table" and entry.path or nil
                        if path == nil or path == "" then
                            return
                        end
                        conf.buffer_previewer_maker(path, self.state.bufnr, {
                            bufname = self.state.bufname,
                            winid = self.state.winid,
                            preview = opts.preview,
                            file_encoding = opts.file_encoding,
                        })
                    end,
                }),
                sorter = conf.generic_sorter(opts),
                attach_mappings = function(prompt_bufnr, _)
                    actions.select_default:replace(function()
                        actions.close(prompt_bufnr)
                        local selection = action_state.get_selected_entry()
                        if selection ~= nil then
                            vim.cmd("edit " .. vim.fn.fnameescape(selection.path))
                        end
                    end)
                    return true
                end,
            })
            :find()
    end

    picker()
end

return M
