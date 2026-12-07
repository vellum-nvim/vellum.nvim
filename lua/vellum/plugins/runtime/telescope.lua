local utils = require("vellum.core.utils")

local M = {}

--- Open a Telescope selection in a split.
---@param prompt_bufnr integer
---@param prompt_buf_type string
---@param split_cmd string
local function telescope_split(prompt_bufnr, prompt_buf_type, split_cmd)
    local selection = require("telescope.actions.state").get_selected_entry()
    local target = ""
    local lnum = 1
    local col = 0
    if selection ~= nil then
        if prompt_buf_type == "buffers" then
            target = selection.bufnr
            lnum = selection.lnum
        end
        if prompt_buf_type == "live_grep" then
            target = selection.cwd .. "/" .. selection.filename
            lnum = selection.lnum
            col = selection.col
        end
        if prompt_buf_type == "find_files" then
            target = selection.cwd .. "/" .. selection[1]
        end
    end
    target = string.gsub(target, " ", "\\ ")
    require("telescope.actions").close(prompt_bufnr)
    if target ~= "" then
        vim.cmd(split_cmd .. " " .. target)
        vim.api.nvim_win_set_cursor(0, { lnum, col })
    end
end

--- Default Telescope options, including the split and buffer mappings.
---@return table
function M.opts()
    return {
        defaults = {
            initial_mode = "insert",
            mappings = {
                i = {
                    ["<C-j>"] = "move_selection_next",
                    ["<C-k>"] = "move_selection_previous",
                    ["<C-n>"] = "cycle_history_next",
                    ["<C-p>"] = "cycle_history_prev",
                    ["<C-c>"] = "close",
                    ["<C-u>"] = "preview_scrolling_up",
                    ["<C-d>"] = "preview_scrolling_down",
                },
            },
        },
        pickers = {
            buffers = {
                mappings = {
                    i = {
                        ["<M-d>"] = function(...)
                            local actions = require("telescope.actions")

                            local old_buf_delete = vim.api.nvim_buf_delete
                            vim.api.nvim_buf_delete = function(bufnr)
                                local result = utils.bdelete(bufnr)
                                vim.api.nvim_buf_delete = old_buf_delete
                                if not result then
                                    error("Buffer not deleted")
                                end
                            end

                            actions.delete_buffer(...)
                        end,
                        ["<M-v>"] = function(bufnr)
                            telescope_split(bufnr, "buffers", "vsplit | buffer")
                        end,
                        ["<M-s>"] = function(bufnr)
                            telescope_split(bufnr, "buffers", "split | buffer")
                        end,
                    },
                },
            },
            live_grep = {
                mappings = {
                    i = {
                        ["<M-v>"] = function(bufnr)
                            telescope_split(bufnr, "live_grep", "vsplit")
                        end,
                        ["<M-s>"] = function(bufnr)
                            telescope_split(bufnr, "live_grep", "split")
                        end,
                    },
                },
            },
            find_files = {
                mappings = {
                    i = {
                        ["<M-v>"] = function(bufnr)
                            telescope_split(bufnr, "find_files", "vsplit")
                        end,
                        ["<M-s>"] = function(bufnr)
                            telescope_split(bufnr, "find_files", "split")
                        end,
                    },
                },
            },
        },
        extensions = {
            fzf = {
                fuzzy = true,
                override_generic_sorter = true,
                override_file_sorter = true,
                case_mode = "smart_case",
            },
        },
    }
end

---@param opts table
function M.setup(opts)
    local telescope = require("telescope")
    telescope.setup(opts)
    telescope.load_extension("fzf")
end

return M
