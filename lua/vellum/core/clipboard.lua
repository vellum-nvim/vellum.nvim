--- Clipboard integration: WSL needs an external Windows clipboard program;
--- everywhere else the unnamed-plus register is used.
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
else
    vim.opt.clipboard = "unnamedplus"
end
