--- Shada handling: defer the shada file until the command line is used and
--- clean up Windows shada temporaries on exit.
local utils = require("vellum.core.utils")

vim.opt.shadafile = "NONE"

vim.api.nvim_create_autocmd({ "CmdlineEnter", "CmdwinEnter" }, {
    once = true,
    callback = function()
        local shada = vim.fs.joinpath(vim.fn.stdpath("state"), "shada/main.shada")
        vim.o.shadafile = shada
        vim.cmd("rshada! " .. shada)
    end,
})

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
