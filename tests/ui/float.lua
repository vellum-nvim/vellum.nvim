local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local float = require("vellum.ui.float")

local buf, win = float.show({
    title = "Test Float",
    lines = { "one", "two" },
    width = 40,
    height = 5,
})

support.truthy(vim.api.nvim_buf_is_valid(buf), "the float buffer is invalid")
support.truthy(vim.api.nvim_win_is_valid(win), "the float window is invalid")

local config = vim.api.nvim_win_get_config(win)
support.eq(config.relative, "editor", "the float is not editor-relative")
support.eq(config.width, 40, "the float width was not applied")
support.eq(config.height, 5, "the float height was not applied")
support.eq(config.col, math.floor((vim.o.columns - 40 - 2) / 2), "the float is not horizontally centered")
support.truthy(config.title ~= nil, "the float title is missing")
support.truthy(config.footer ~= nil, "the default footer is missing")

support.eq(vim.api.nvim_get_option_value("modifiable", { buf = buf }), false, "the float buffer is writable")
support.eq(vim.api.nvim_get_option_value("number", { win = win }), false, "line numbers were kept")
support.eq(vim.api.nvim_get_option_value("signcolumn", { win = win }), "no", "the sign column was kept")
local mapping = vim.fn.maparg("q", "n", false, true)
support.truthy(mapping.buffer == 1, "the close mapping is not buffer-local")

vim.api.nvim_win_close(win, true)
vim.api.nvim_buf_delete(buf, { force = true })

-- Reusing a buffer and disabling the footer.
local reused = vim.api.nvim_create_buf(false, true)
vim.api.nvim_buf_set_lines(reused, 0, -1, false, { "reused" })
local _, reused_win = float.open({ buf = reused, width = 30, height = 3, footer = false })
local reused_config = vim.api.nvim_win_get_config(reused_win)
support.falsy(reused_config.footer, "footer = false did not remove the footer")
support.falsy(reused_config.title, "a title appeared without one")
vim.api.nvim_win_close(reused_win, true)
vim.api.nvim_buf_delete(reused, { force = true })

-- The default width follows the longest content line, with a 40-column floor.
local auto_buf, auto_win = float.show({ lines = { "abcdefghij" } })
local auto_config = vim.api.nvim_win_get_config(auto_win)
support.eq(auto_config.width, 40, "the content width was not applied")
vim.api.nvim_win_close(auto_win, true)
vim.api.nvim_buf_delete(auto_buf, { force = true })

support.finish("ui/float")
