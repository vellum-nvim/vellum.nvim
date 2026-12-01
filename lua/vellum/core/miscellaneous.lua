local config = require("vellum.config")
local utils = require("vellum.core.utils")

local clip_path

if utils.is_wsl then
    local function exists(path)
        return path ~= nil and path ~= "" and vim.uv.fs_stat(path) ~= nil
    end

    clip_path = vim.fs.joinpath(vim.fn.stdpath("config"), "bin/uclip.exe")
    if not exists(clip_path) then
        local candidates = {
            "/mnt/c/Windows/System32/clip.exe",
            vim.fn.exepath("clip.exe"),
        }
        clip_path = nil
        for _, candidate in ipairs(candidates) do
            if exists(candidate) then
                clip_path = candidate
                break
            end
        end
    end
end

if utils.is_wsl then
    if clip_path ~= nil then
        vim.api.nvim_create_autocmd("TextYankPost", {
            callback = function()
                if vim.v.event.operator == "y" then
                    vim.fn.system({ clip_path }, vim.fn.getreg("0"))
                end
            end,
        })
    end
elseif not utils.is_vscode then
    vim.opt.clipboard = "unnamedplus"
end

if not utils.is_vscode then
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
end

if utils.is_windows then
    vim.api.nvim_create_autocmd("VimLeavePre", {
        group = vim.api.nvim_create_augroup("RemoveShadaTmp", { clear = true }),
        callback = function()
            local dir = vim.fs.joinpath(vim.fn.stdpath("data"), "shada")
            local shada_dir = vim.uv.fs_scandir(dir)
            if shada_dir == nil then
                return
            end

            local shada_temp = ""
            while shada_temp ~= nil do
                if string.find(shada_temp, ".tmp.") then
                    local full_path = vim.fs.joinpath(dir, shada_temp)
                    os.remove(full_path)
                end
                shada_temp = vim.uv.fs_scandir_next(shada_dir)
            end
        end,
    })
end
