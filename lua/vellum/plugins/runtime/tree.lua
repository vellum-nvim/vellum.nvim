local utils = require("vellum.core.utils")

local M = {}

--- Files that the tree opens with the system handler instead of an editor buffer.
local extensions_opened_externally = {
    "avi",
    "bmp",
    "doc",
    "docx",
    "exe",
    "flv",
    "gif",
    "jpg",
    "jpeg",
    "m4a",
    "mov",
    "mp3",
    "mp4",
    "mpeg",
    "mpg",
    "pdf",
    "png",
    "ppt",
    "pptx",
    "psd",
    "pub",
    "rar",
    "rtf",
    "tif",
    "tiff",
    "wav",
    "xls",
    "xlsx",
    "zip",
}

--- Default `nvim-tree` options, including its full on-attach keymap table.
---@return table
function M.opts()
    return {
        on_attach = function(bufnr)
            local api = require("nvim-tree.api")
            local opt = { buffer = bufnr, silent = true }

            api.config.mappings.default_on_attach(bufnr)

            utils.group_map({
                edit = {
                    "n",
                    "<CR>",
                    function()
                        local node = api.tree.get_node_under_cursor()
                        if node.name ~= ".." and node.fs_stat.type == "file" then
                            if vim.list_contains(extensions_opened_externally, node.extension) then
                                api.node.run.system()
                                return
                            end
                        end

                        api.node.open.edit()
                    end,
                },
                vertical_split = { "n", "V", api.node.open.vertical },
                horizontal_split = { "n", "H", api.node.open.horizontal },
                toggle_hidden_file = { "n", ".", api.tree.toggle_hidden_filter },
                reload = { "n", "<F5>", api.tree.reload },
                create = { "n", "a", api.fs.create },
                remove = { "n", "d", api.fs.remove },
                rename = { "n", "r", api.fs.rename },
                cut = { "n", "x", api.fs.cut },
                copy = { "n", "y", api.fs.copy.node },
                paste = { "n", "p", api.fs.paste },
                system_run = { "n", "s", api.node.run.system },
                show_info = { "n", "i", api.node.show_info_popup },
            }, opt)
        end,
        renderer = {
            group_empty = true,
        },
        git = {
            enable = false,
        },
        update_focused_file = {
            enable = true,
        },
        filters = {
            dotfiles = false,
            custom = { "node_modules", "^Desktop\\.ini$", "^\\.DS_Store$", "^\\.git$" },
            exclude = { ".gitignore" },
        },
        respect_buf_cwd = true,
        view = {
            width = 30,
            side = "left",
            signcolumn = "yes",
        },
        actions = {
            open_file = {
                resize_window = true,
                quit_on_open = true,
            },
        },
    }
end

return M
