local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local stub = support.stub_pack()

require("vellum").setup({
    preset = "vscode",
    plugins = {
        autopairs = { config = function() end },
        hop = { opts = false, config = function() end },
        surround = { config = function() end },
        ["grug-far"] = { config = function() end },
        test_ok = {
            "owner/test-ok",
            event = "User VellumCheckOk",
            config = function() end,
        },
        test_fail = {
            "owner/test-fail",
            event = "User VellumCheckFail",
            config = function()
                error("check boom")
            end,
        },
    },
})

local lifecycle = require("vellum.commands.lifecycle")
support.eq(vim.fn.exists(":VellumCheck"), 2, "VellumCheck is missing")

local result = lifecycle.check()
support.eq(#result.failed, 1, "check should report exactly one failure")
support.eq(result.failed[1].name, "test_fail", "check reported the wrong failure")
support.truthy(tostring(result.failed[1].error):find("check boom", 1, true) ~= nil, "the failure lost its error")
support.eq(#result.passed, 5, "check lost a passing section")
support.falsy(lifecycle.check_passed(result), "check_passed() accepted a failure")

local lines = lifecycle.check_lines(result)
local text = table.concat(lines, "\n")
support.truthy(text:find("Failed", 1, true) ~= nil, "the check report has no failure section")
support.truthy(text:find("test_fail", 1, true) ~= nil, "the check report misses the failed section")
support.truthy(text:find("check boom", 1, true) ~= nil, "the check report misses the error")

local buf, win = lifecycle.show_check(result)
support.truthy(vim.api.nvim_win_is_valid(win), "the check report did not open")
vim.api.nvim_win_close(win, true)
vim.api.nvim_buf_delete(buf, { force = true })

stub.restore()
support.finish("commands/check")
