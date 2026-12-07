local support = dofile("tests/support/init.lua")
support.prepend_rtp()

vim.g.mapleader = " "

local utils = require("vellum.core.utils")

local ordered = {}
for key in utils.ordered_pair({ b = 2, a = 1, c = 3 }) do
    ordered[#ordered + 1] = key
end
support.eq(ordered, { "a", "b", "c" }, "ordered_pair is not sorted")

support.eq(utils.find({ a = 1, b = 2 }, 2), "b", "utils.find failed")
support.falsy(utils.find({ a = 1 }, 9), "utils.find accepted a missing value")

utils.group_map({
    demo = { "n", "<leader>xq", "<Cmd>echo 'mapped'<CR>" },
})
support.truthy(vim.fn.maparg(" xq", "n") ~= "", "group_map did not create the mapping")

local buf = vim.api.nvim_create_buf(false, true)
local width = math.min(40, vim.o.columns - 2)
local height = math.min(10, vim.o.lines - 2)
local win = utils.centered_float({ buf = buf, width = width, height = height, title = "test" })
local float_config = vim.api.nvim_win_get_config(win)
support.eq(float_config.relative, "editor", "centered_float is not editor-relative")
support.eq(float_config.col, math.floor((vim.o.columns - width - 2) / 2), "centered_float is not horizontally centered")
support.eq(float_config.row, math.floor((vim.o.lines - height - 2) / 2), "centered_float is not vertically centered")
support.falsy(float_config.title == nil, "centered_float lost its title")
support.falsy(float_config.footer == nil, "centered_float lost its default footer")
vim.api.nvim_win_close(win, true)

local plain_win = utils.centered_float({ buf = buf, width = width, height = height, style = "minimal", footer = false })
local plain_config = vim.api.nvim_win_get_config(plain_win)
support.falsy(plain_config.title, "centered_float added a title without one")
support.falsy(plain_config.footer, "centered_float added a footer when footer = false")
vim.api.nvim_win_close(plain_win, true)
vim.api.nvim_buf_delete(buf, { force = true })

local function echo(text)
    if utils.is_windows then
        return { "cmd", "/c", "echo " .. text }
    end
    return { "sh", "-c", "echo " .. text }
end

local results = {}
utils.system(echo("first"), { text = true }, function(out)
    results.first = vim.trim(out.stdout or "")
end)
utils.system(echo("second"), { text = true }, function(out)
    results.second = vim.trim(out.stdout or "")
end)
support.wait_for(function()
    return results.first ~= nil and results.second ~= nil
end, "utils.system callbacks did not both run")
support.eq(results.first, "first", "utils.system mixed up the first result")
support.eq(results.second, "second", "utils.system mixed up the second result")

support.finish("core/utils")
