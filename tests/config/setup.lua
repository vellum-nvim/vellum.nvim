local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.forbid_install()

vim.g.mapleader = ";"

local before_core = false
local after_setup = false
local ft_flag = false

local vellum = require("vellum")
vellum.setup({
    preset = "minimal",
    plugins = false,
    keymaps = {
        user_map = { "n", "<leader>xu", "<Cmd>echo 'user'<CR>" },
        quickfix_next = false,
    },
    ft = {
        lua = function()
            ft_flag = true
        end,
    },
    hooks = {
        before_core = function()
            before_core = true
            assert(vim.fn.exists(":VellumInfo") == 0, "commands were registered before the core loaded")
        end,
        after_setup = function()
            after_setup = true
            assert(vim.fn.exists(":VellumInfo") == 2, "the core commands are missing in after_setup")
        end,
    },
})

local config = vellum.config
local state = vellum.state

support.truthy(before_core, "hooks.before_core did not run")
support.truthy(after_setup, "hooks.after_setup did not run")
support.eq(config.preset, "minimal", "preset was not recorded")
support.eq(config.leader, ";", "an existing mapleader wins")
support.eq(vim.g.maplocalleader, ",", "the default localleader is applied")
support.eq(config.localleader, ",", "the effective localleader is written back")
support.eq(vim.tbl_count(state.plugins), 17, "minimal enables 17 plugins")
support.truthy(state.plugins.telescope ~= nil, "telescope is missing from minimal")
support.falsy(state.plugins["blink-cmp"], "blink-cmp should not be enabled without the lsp extra")
support.falsy(state.plugins["render-markdown"], "render-markdown is not part of minimal")
support.eq(vim.tbl_count(state.colorschemes), 21, "colorscheme variants")
support.eq(#state.lsp, 0, "core ships no LSP registrations")
support.truthy(next(state.symbols) ~= nil, "symbols were not loaded")
support.falsy(state.startup_time, "the removed top-level startup_time field is back")
support.falsy(state.undotree_buffer, "the removed undotree_buffer field is back")
support.falsy(state.telescope_split, "the removed telescope_split field is back")
support.falsy(state.transparent_augroup, "the removed transparent_augroup field is back")
support.falsy(state.transparent_autocmd, "the removed transparent_autocmd field is back")
support.falsy(state.profile.plugins_state, "the removed plugins_state field is back")

support.truthy(vim.fn.exists(":VellumInfo") == 2, "VellumInfo is missing")
support.truthy(vim.fn.exists(":VellumTerm") == 2, "VellumTerm is missing")
support.truthy(vim.fn.exists(":VellumUpdate") == 0, "lifecycle commands must not exist with plugins = false")
support.truthy(vim.fn.exists(":VellumProfile") == 0, "VellumProfile must not exist with plugins = false")

support.truthy(vim.fn.maparg(";xu", "n") ~= "", "user keymap was not applied")
support.truthy(vim.fn.maparg(";qn", "n") == "", "keymaps = false did not remove the default mapping")
support.truthy(vim.fn.maparg(";ul", "n") == "", "the profile keymap must be removed with plugins = false")

vim.cmd("enew")
vim.bo.filetype = "lua"
support.truthy(ft_flag, "user FileType callback did not run")
support.eq(vim.wo.colorcolumn, "120", "the default lua FileType callback did not run")

local messages, restore = support.capture_notify()
vellum.setup({ plugins = false })
support.eq(#messages, 1, "a second setup() must warn exactly once")
support.truthy(tostring(messages[1].message):find("already run", 1, true) ~= nil, "the idempotence warning is unclear")
support.eq(vim.tbl_count(state.plugins), 17, "a second setup() changed the plugin table")
restore()

support.truthy(type(vellum.utils) == "table", "require('vellum').utils is missing")
support.truthy(type(vellum.terminal) == "table", "require('vellum').terminal is missing")

support.finish("config/setup")
