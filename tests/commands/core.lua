local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.forbid_install()

require("vellum").setup({ plugins = false })

for _, name in ipairs({
    "VellumInfo",
    "VellumConfig",
    "VellumLsp",
    "VellumExtras",
    "VellumAbout",
    "VellumHealth",
    "VellumTerm",
    "VellumTokei",
    "VellumView",
    "VellumYank",
    "VellumRepeat",
    "LspInfo",
    "VellumColorscheme",
}) do
    support.eq(vim.fn.exists(":" .. name), 2, name .. " is missing")
end

for _, name in ipairs({ "VellumProfile", "VellumUpdate", "VellumBuild", "VellumCheck", "VellumClean" }) do
    support.eq(vim.fn.exists(":" .. name), 0, name .. " must not exist with plugins = false")
end

-- A read-only view opens a centered float and closes with `q`.
local buf, win = require("vellum.ui.info").show()
support.truthy(vim.api.nvim_buf_is_valid(buf), "the info buffer is invalid")
support.truthy(vim.api.nvim_win_is_valid(win), "the info window is invalid")
local window_config = vim.api.nvim_win_get_config(win)
support.eq(window_config.relative, "editor", "the info float is not editor-relative")
support.eq(vim.api.nvim_get_option_value("modifiable", { buf = buf }), false, "the info buffer is writable")
support.truthy(vim.fn.maparg("q", "n", false, true).buffer == 1, "the close mapping is not buffer-local")
vim.api.nvim_win_close(win, true)
vim.api.nvim_buf_delete(buf, { force = true })

-- The undotree mapping was removed with the state field that backed it.
support.truthy(vim.fn.maparg(" uu", "n") == "", "the broken <leader>uu mapping still exists")
support.truthy(vim.fn.maparg(" ul", "n") == "", "the profile mapping still exists with plugins = false")
support.truthy(vim.fn.maparg(" qn", "n") ~= "", "the quickfix mapping is missing")

-- :VellumRepeat accepts an explicit count.
local hits = 0
vim.api.nvim_create_user_command("VellumTestHit", function()
    hits = hits + 1
end, {})
vim.cmd("VellumRepeat 4 VellumTestHit")
support.eq(hits, 4, ":VellumRepeat ignored the count")

support.finish("commands/core")
