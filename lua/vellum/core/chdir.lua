--- Working-directory behavior: Neovide's startup directory and auto-chdir on
--- buffer entry.
local config = require("vellum.config")
local utils = require("vellum.core.utils")

if utils.is_neovide and config.startup_dir then
    local dir = vim.fn.expand(config.startup_dir)
    if vim.fn.isdirectory(dir) == 1 then
        vim.fn.chdir(dir)
    end
end

vim.api.nvim_create_autocmd("BufEnter", {
    group = vim.api.nvim_create_augroup("AutoChdir", { clear = true }),
    callback = function()
        if not config.auto_chdir then
            return
        end

        local exclude_filetype = config.chdir_exclude_filetype
        if exclude_filetype == nil or type(exclude_filetype) ~= "table" then
            exclude_filetype = { "NvimTree", "help" }
        end

        local exclude_buftype = config.chdir_exclude_buftype
        if exclude_buftype == nil or type(exclude_buftype) ~= "table" then
            exclude_buftype = { "terminal", "nofile" }
        end

        if utils.find(exclude_filetype, vim.bo.filetype) or utils.find(exclude_buftype, vim.bo.buftype) then
            return
        end

        vim.api.nvim_set_current_dir(utils.get_root())
    end,
})
