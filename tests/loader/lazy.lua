local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local hits = {}
local stub = support.stub_pack({ skip_sections = { test_missing = true } })

require("vellum").setup({
    preset = "vscode",
    plugins = {
        test_init = {
            "owner/test-init",
            lazy = false,
            config = function()
                hits.init = true
            end,
        },
        test_event = {
            "owner/test-event",
            event = "User VellumTestEvent",
            config = function()
                hits.event = true
            end,
        },
        test_ft = {
            "owner/test-ft",
            ft = "lua",
            config = function()
                hits.ft = true
            end,
        },
        test_cmd = {
            "owner/test-cmd",
            cmd = "VellumTestLoad",
            config = function()
                hits.cmd = true
            end,
        },
        test_keys = {
            "owner/test-keys",
            keys = {
                {
                    "<leader>xt",
                    function()
                        hits.key = true
                    end,
                    desc = "test key",
                },
            },
            config = function()
                hits.keys_loaded = true
            end,
        },
        test_missing = {
            "owner/test-missing",
            event = "User VellumNever",
            config = function()
                hits.missing = true
            end,
        },
    },
})

local loader = require("vellum.loader")
local state = require("vellum.state")

support.truthy(hits.init, "a lazy = false section did not load at startup")
support.falsy(hits.event, "an event section loaded before its event")
support.falsy(hits.ft, "a filetype section loaded before its filetype")
support.falsy(hits.cmd, "a command section loaded before its command")
support.falsy(hits.keys_loaded, "a key section loaded before its key")
support.falsy(hits.missing, "a section that is not installed was loaded")

support.truthy(loader.is_registered("test_event"), "the event section has no load function")
support.falsy(loader.is_registered("test_missing"), "a section that is not installed is registered")
local missing_ok, missing_err = loader.load("test_missing")
support.falsy(missing_ok, "load() accepted a section that is not installed")
support.truthy(tostring(missing_err):find("not installed", 1, true) ~= nil, "the missing-install error is unclear")
local unknown_ok, unknown_err = loader.load("not_a_section")
support.falsy(unknown_ok, "load() accepted an unknown section")
support.truthy(tostring(unknown_err):find("not a configured", 1, true) ~= nil, "the unknown-section error is unclear")

support.eq(vim.fn.exists(":VellumTestLoad"), 2, "the command proxy was not registered")
support.truthy(vim.fn.maparg(" xt", "n") ~= "", "the key trigger mapping was not installed")
support.eq(state.profile.plugins_trigger.test_init.type, "init", "the init trigger was not recorded")

vim.api.nvim_exec_autocmds("User", { pattern = "VellumTestEvent" })
support.truthy(hits.event, "the event trigger did not load the section")
support.eq(state.profile.plugins_trigger.test_event.type, "event", "the event trigger was not recorded")
support.eq(state.profile.plugins_trigger.test_event.value, "VellumTestEvent", "the event trigger value is wrong")

vim.cmd("enew")
vim.bo.filetype = "lua"
support.truthy(hits.ft, "the filetype trigger did not load the section")
support.eq(state.profile.plugins_trigger.test_ft.type, "ft", "the filetype trigger was not recorded")

vim.cmd("VellumTestLoad")
support.truthy(hits.cmd, "the command trigger did not load the section")
support.eq(state.profile.plugins_trigger.test_cmd.type, "cmd", "the command trigger was not recorded")
support.eq(state.profile.plugins_trigger.test_cmd.value, "VellumTestLoad", "the command trigger value is wrong")

local mapping = vim.fn.maparg(" xt", "n", false, true)
support.truthy(type(mapping.callback) == "function", "the key trigger has no Lua callback")
mapping.callback()
support.truthy(hits.keys_loaded, "the key trigger did not load the section")
support.eq(state.profile.plugins_trigger.test_keys.type, "keys", "the key trigger was not recorded")

support.truthy(loader.load("test_event"), "an already loaded section returned false")

stub.restore()
support.finish("loader/lazy")
