local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.forbid_install()

require("vellum").setup({ plugins = false })

local state = require("vellum.state")
local theme = require("vellum.plugins.theme")

-- Provide a real `:colorscheme` target and its setup module without a plugin.
local colors_root = vim.fn.tempname()
vim.fn.mkdir(vim.fs.joinpath(colors_root, "colors"), "p")
local colors_file = assert(io.open(vim.fs.joinpath(colors_root, "colors", "tokyonight.vim"), "w"))
colors_file:write('hi clear\nlet g:colors_name = "tokyonight"\n')
colors_file:close()
vim.opt.rtp:prepend(colors_root)

local setup_opts = nil
package.loaded["tokyonight"] = {
    setup = function(opts)
        setup_opts = opts
    end,
}

local applied = 0
vim.api.nvim_create_autocmd("User", {
    pattern = "VellumAfter colorscheme",
    callback = function()
        applied = applied + 1
    end,
})

support.truthy(theme.apply("tokyonight"), "theme.apply() failed for a valid variant")
support.eq(setup_opts.style, "moon", "the variant setup table was not passed")
support.eq(setup_opts.transparent, true, "the variant transparency setup was not passed")
support.eq(setup_opts.styles.comments.italic, true, "the variant style table was not passed")
support.eq(state.colorscheme, "tokyonight", "the active colorscheme was not recorded")
support.eq(vim.o.background, "dark", "the background was not applied")
support.truthy(vim.g.colors_name == "tokyonight", "the colorscheme did not load")
support.eq(applied, 1, "VellumAfter colorscheme did not fire once")
support.eq(vim.api.nvim_get_hl(0, { name = "Visual" }).reverse, true, "the Visual highlight was not set")

support.truthy(not theme.apply("not-a-colorscheme"), "theme.apply() accepted an unknown variant")

theme.cache("tokyonight")
support.eq(theme.cached(), "tokyonight", "the colorscheme cache round-trip failed")
vim.fn.delete(vim.fs.joinpath(vim.fn.stdpath("data"), "colorscheme"))

-- The command applies and caches a valid variant.
vim.cmd("VellumColorscheme tokyonight")
support.eq(theme.cached(), "tokyonight", "VellumColorscheme did not cache the selection")
support.eq(state.colorscheme, "tokyonight", "VellumColorscheme did not apply the selection")
local completion = vim.fn.getcompletion("VellumColorscheme ", "cmdline")
support.contains(completion, "tokyonight", "VellumColorscheme completion is missing variants")

-- Startup applies the cached/default variant when its event fires.
state.colorscheme = nil
vim.fn.delete(vim.fs.joinpath(vim.fn.stdpath("data"), "colorscheme"))
local before = applied
theme.start()
local startup_event = "VeryLazy"
if state.plugins.transparent ~= nil then
    startup_event = "VellumAfter transparent"
end
vim.api.nvim_exec_autocmds("User", { pattern = startup_event })
support.eq(state.colorscheme, "tokyonight", "the startup theme did not apply the default")
support.eq(applied, before + 1, "the startup theme did not fire the colorscheme event")

vim.fn.delete(colors_root, "rf")

support.finish("plugins/theme")
