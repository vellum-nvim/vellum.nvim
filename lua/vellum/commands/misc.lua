--- Small utility commands: repeat, view, yank, LspInfo, and colorscheme.
local state = require("vellum.state")

local M = {}

local registered = false

--- Register the misc command set.
function M.register()
    if registered then
        return
    end
    registered = true

    vim.api.nvim_create_user_command("VellumRepeat", function(args)
        local count = args.count > 0 and args.count or 1
        for _ = 1, count do
            vim.cmd(args.args)
        end
    end, { nargs = "+", count = true, complete = "command" })

    vim.api.nvim_create_user_command("VellumView", function(args)
        local path = vim.fs.joinpath(vim.fn.stdpath("data"), "vellum-view.txt")
        if args.args == "" then
            vim.cmd("edit " .. path)
        else
            vim.cmd(string.format(
                [[
                    redir! > %s
                    silent %s
                    redir END
                    edit %s
                ]],
                path,
                args.args,
                path
            ))
        end
    end, { nargs = "*", complete = "command" })

    vim.api.nvim_create_user_command("VellumYank", function(args)
        vim.cmd(string.format(
            [[
                redir @+>
                silent %s
                redir END
                lua vim.notify("Content yanked to system clipboard")
            ]],
            args.args
        ))
    end, { nargs = "+", complete = "command" })

    vim.api.nvim_create_user_command("LspInfo", function()
        vim.cmd("checkhealth vim.lsp")
    end, { nargs = 0 })

    vim.api.nvim_create_user_command("VellumColorscheme", function(args)
        local theme = require("vellum.plugins.theme")
        if theme.apply(args.args) then
            theme.cache(args.args)
        end
    end, {
        nargs = 1,
        complete = function()
            return vim.tbl_keys(state.colorschemes)
        end,
    })
end

return M
