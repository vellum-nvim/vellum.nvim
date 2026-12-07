--- Terminal and code-count commands.
local float = require("vellum.ui.float")
local terminal = require("vellum.core.terminal")
local utils = require("vellum.core.utils")

local M = {}

local registered = false

--- Register the terminal command set.
function M.register()
    if registered then
        return
    end
    registered = true

    vim.api.nvim_create_user_command("VellumTerm", function(args)
        terminal.command(args.args, args.count)
    end, {
        nargs = "*",
        count = true,
        complete = function(arglead)
            return terminal.complete(arglead)
        end,
    })

    vim.api.nvim_create_user_command("VellumTokei", function()
        if vim.fn.executable("tokei") == 0 then
            vim.notify("Tokei is not installed!", vim.log.levels.WARN)
            return
        end

        local pwd = utils.get_root()

        utils.system({ "tokei" }, { cwd = pwd, text = true }, function(out)
            if out.code ~= 0 then
                vim.notify("Tokei encountered an unexpected error: " .. out.stderr, vim.log.levels.WARN)
                return
            end

            local content = vim.split(out.stdout, "\n")

            local win_height = vim.fn.winheight(0)
            local min_height = math.floor(win_height * 0.3)
            local max_height = math.floor(win_height * 0.8)
            local height = math.min(math.max(#content, min_height), max_height)

            float.show({ title = "Tokei " .. pwd, lines = content, width = 80, height = height })
        end)
    end, { nargs = 0 })
end

return M
