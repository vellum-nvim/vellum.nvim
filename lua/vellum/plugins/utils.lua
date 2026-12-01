local state = require("vellum.state")
local utils = {}

---@param colorscheme_name string
utils.colorscheme = function(colorscheme_name, transparent)
    state.colorscheme = colorscheme_name

    local colorscheme = state.colorschemes[colorscheme_name]
    if not colorscheme then
        vim.notify(colorscheme_name .. " is not a valid colorscheme!", vim.log.levels.ERROR)
        return
    end

    local plugin = state.colorscheme_plugins[colorscheme.name]
    if plugin ~= nil then
        vim.cmd.packadd(plugin)
        state.profile.plugins[plugin] = "loaded"
        state.profile.plugins_trigger[plugin] = { type = "colorscheme" }
    end

    if type(colorscheme.setup) == "table" then
        require(colorscheme.name).setup(colorscheme.setup)
    elseif type(colorscheme.setup) == "function" then
        colorscheme.setup()
    end

    vim.cmd("colorscheme " .. colorscheme.name)
    vim.o.background = colorscheme.background

    vim.api.nvim_set_hl(0, "Visual", { reverse = true })

    vim.api.nvim_exec_autocmds("User", { pattern = "VellumAfter colorscheme" })

    if
        transparent ~= false
        and not require("vellum.core.utils").is_vscode
        and state.plugins["transparent"] ~= nil
        and state.plugins["transparent"].enabled ~= false
    then
        if colorscheme.transparent then
            ---@diagnostic disable-next-line: param-type-mismatch
            pcall(vim.cmd, "TransparentEnable")
        else
            ---@diagnostic disable-next-line: param-type-mismatch
            pcall(vim.cmd, "TransparentDisable")
        end
    end
end

vim.api.nvim_create_user_command("VellumColorscheme", function(args)
    local colorscheme = args.args
    utils.colorscheme(colorscheme)
    local colorscheme_cache = vim.fs.joinpath(vim.fn.stdpath("data"), "colorscheme")
    local f = io.open(colorscheme_cache, "w")
    f:write(colorscheme)
    f:close()
end, {
    nargs = 1,
    complete = function(_, _)
        return vim.tbl_keys(state.colorschemes)
    end,
})

utils.select_colorscheme = function()
    local status, _ = pcall(require, "telescope")
    if not status then
        return
    end

    local pickers = require("telescope.pickers")
    local finders = require("telescope.finders")
    local conf = require("telescope.config").values
    local actions = require("telescope.actions")
    local action_state = require("telescope.actions.state")

    local function picker(opts)
        opts = opts or {}

        local colorschemes = state.colorschemes
        local suffix_current = " (current)"
        local results = { state.colorscheme .. suffix_current }
        for name, _ in require("vellum.core.utils").ordered_pair(colorschemes) do
            if name ~= state.colorscheme then
                results[#results + 1] = name
            end
        end

        pickers
            .new(opts, {
                prompt_title = "Colorschemes",
                finder = finders.new_table({
                    entry_maker = function(entry)
                        local pattern = string.gsub(suffix_current, "%(", "%%%(")
                        pattern = string.gsub(pattern, "%)", "%%%)")
                        local colorscheme, _ = string.gsub(entry, pattern, "")

                        return {
                            value = colorscheme,
                            display = entry,
                            ordinal = entry,
                        }
                    end,
                    results = results,
                }),
                sorter = conf.generic_sorter(opts),
                attach_mappings = function(prompt_bufnr, _)
                    local original_colorscheme = state.colorscheme
                    local should_restore_colorscheme = false

                    local function set_colorscheme_by_selection()
                        local selection = action_state.get_selected_entry()
                        if selection == nil then
                            return
                        end

                        local colorscheme = selection.value
                        utils.colorscheme(colorscheme)
                        return colorscheme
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
                            if should_restore_colorscheme then
                                utils.colorscheme(original_colorscheme)
                            end
                        end,
                    })

                    actions.select_default:replace(function()
                        local colorscheme = set_colorscheme_by_selection()
                        if colorscheme == nil then
                            return
                        end

                        local colorscheme_cache = vim.fs.joinpath(vim.fn.stdpath("data"), "colorscheme")
                        local f = io.open(colorscheme_cache, "w")
                        f:write(colorscheme)
                        f:close()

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

utils.view_configuration = function()
    local status, _ = pcall(require, "telescope")
    if not status then
        return
    end

    local pickers = require("telescope.pickers")
    local finders = require("telescope.finders")
    local conf = require("telescope.config").values
    local actions = require("telescope.actions")
    local action_state = require("telescope.actions.state")
    local previewers = require("telescope.previewers.buffer_previewer")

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

return utils
