local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local transparent = require("vellum.plugins.runtime.transparent")
local original_get_hl = vim.api.nvim_get_hl

-- Requiring the module must not patch the global highlight API.
support.eq(vim.api.nvim_get_hl, original_get_hl, "requiring the transparent runtime patched nvim_get_hl")

vim.api.nvim_set_hl(0, "Normal", { fg = "#ffffff", bg = "#000000" })
package.loaded["transparent"] = {
    setup = function() end,
    clear = function() end,
}

transparent.init()
transparent.setup({})
support.truthy(vim.api.nvim_get_hl ~= original_get_hl, "transparent did not install its scoped patch")
transparent.restore()
support.eq(vim.api.nvim_get_hl, original_get_hl, "transparent.restore() did not restore nvim_get_hl")

local treesitter = require("vellum.plugins.runtime.treesitter")
support.eq(type(treesitter.missing), "function", "treesitter.missing is missing")
support.eq(type(treesitter.install), "function", "treesitter.install is missing")
support.eq(type(treesitter.missing({ "lua" })), "table", "treesitter.missing did not return a list")

local tree = require("vellum.plugins.runtime.tree")
local tree_opts = tree.opts()
support.eq(type(tree_opts.on_attach), "function", "tree.opts() has no on_attach")
support.eq(tree_opts.git.enable, false, "tree git integration should stay disabled")

local telescope = require("vellum.plugins.runtime.telescope")
local telescope_opts = telescope.opts()
support.truthy(telescope_opts.defaults.initial_mode == "insert", "telescope initial mode changed")
support.eq(type(telescope.setup), "function", "telescope.setup is missing")

local autopairs = require("vellum.plugins.runtime.autopairs")
support.eq(type(autopairs.setup), "function", "autopairs.setup is missing")

package.loaded["nvim-treesitter"] = {
    setup = function() end,
    install = function() end,
}
package.loaded["rainbow-delimiters"] = {
    strategy = { ["global"] = {}, ["local"] = {} },
    enable = function() end,
}
treesitter.setup({ ensure_installed = {} })

support.finish("plugins/runtime")
