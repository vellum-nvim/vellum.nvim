local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({ plugins = false })

local vellum = require("vellum")
local state = vellum.state

assert(_G.Vellum == nil, "the Vellum global should not exist")
assert(vim.fn.exists(":VellumTerm") == 2, "VellumTerm command is missing")
assert(vim.fn.exists(":VellumHealth") == 2, "VellumHealth command is missing")
assert(vim.fn.exists(":VellumInfo") == 2, "VellumInfo command is missing")
assert(vim.fn.exists(":VellumConfig") == 2, "VellumConfig command is missing")
assert(vim.fn.exists(":VellumLsp") == 2, "VellumLsp command is missing")
assert(vim.fn.exists(":VellumExtras") == 2, "VellumExtras command is missing")
assert(vim.fn.exists(":VellumProfile") == 0, "VellumProfile should not exist without plugins")
assert(vim.fn.exists(":VellumUpdate") == 0, "VellumUpdate should not exist without plugins")
assert(vim.fn.exists(":VellumCheck") == 0, "VellumCheck should not exist without plugins")
assert(vim.fn.exists(":VellumClean") == 0, "VellumClean should not exist without plugins")
assert(vim.fn.exists(":VellumBuild") == 0, "VellumBuild should not exist without plugins")
local version = require("vellum.version")
assert(type(version.version) == "string" and version.version:match("^%d+%.%d+%.%d+"), "version metadata is missing")
assert(version.tag == "v" .. version.version, "version tag does not match the version")
assert(require("vellum.version").repository == "https://github.com/vellum-nvim/vellum.nvim", "repository URL is stale")
assert(#require("vellum.info").lines() > 0, "VellumInfo has no content")
assert(#require("vellum.config_view").lines() > 0, "VellumConfig has no content")
assert(#require("vellum.lsp.info").lines() > 0, "VellumLsp has no content")
assert(#require("vellum.extras").lines() > 0, "VellumExtras has no content")
assert(#require("vellum.extras").available() > 0, "built-in extras registry is empty")
assert(
    pcall(function()
        require("vellum.health").check()
    end),
    "aggregated health check failed"
)
assert(vim.g.mapleader == " ", "leader is not set")
assert(vim.g.maplocalleader == ",", "localleader is not set")
assert(vim.fn.maparg(" qn", "n") ~= "", "<leader>qn is not mapped")
assert(#vim.api.nvim_get_autocmds({ group = "VellumFt" }) > 0, "filetype autocmds are missing")
assert(state.plugins["blink-cmp"] == nil, "blink-cmp should not be enabled without the lsp extra")
assert(state.plugins["mason"] == nil, "mason should not be enabled without the lsp extra")
assert(state.plugins["fidget"] == nil, "fidget should not be in the base preset")
assert(state.plugins["render-markdown"] ~= nil, "render-markdown section is missing")
assert(state.plugins["render-markdown"].opts.link.wiki.enabled == true, "WikiLink rendering is not enabled")
assert(state.plugins["markdown-preview"] == nil, "markdown-preview should not be bundled")
assert(state.plugins.luasnip == nil, "luasnip should not be bundled")
assert(state.plugins.obsidian == nil, "obsidian should not be bundled")
assert(state.plugins["code-runner"] == nil, "code-runner should not be bundled")
assert(next(state.lsp) == nil, "core should not ship default LSP server registrations")
assert(#vim.tbl_keys(state.colorschemes) > 0, "colorschemes are missing")

local config = require("vellum.config")
assert(#config.treesitter_parsers == 26, "the full preset should use the default 26-parser list")
assert(config.mason_aliases.ruff_format == "ruff", "ruff_format should resolve to the ruff Mason package")
local defaults = {
    demo = {
        "owner/demo",
        opts = { keep = 1, nested = { left = 2 }, list = { 1, 2 } },
    },
}
local merged = config.merge_plugin_sections(defaults, {
    demo = {
        opts = { nested = { right = 3 }, list = { 9 } },
    },
})
assert(merged.demo[1] == "owner/demo", "section source was lost during merge")
assert(merged.demo.opts.keep == 1, "default opts were not preserved")
assert(merged.demo.opts.nested.left == 2 and merged.demo.opts.nested.right == 3, "opts were not deep-merged")
assert(#merged.demo.opts.list == 1 and merged.demo.opts.list[1] == 9, "arrays should be replaced, not merged")

local replaced = config.merge_plugin_sections(defaults, {
    demo = { replace = true, opts = { only = true } },
})
assert(replaced.demo.opts.keep == nil and replaced.demo.opts.only == true, "replace = true did not replace the section")

local opts = require("vellum.plugins.opts")
local resolved = opts.resolve({
    _default_opts = { keep = 1, nested = { left = 2 } },
    opts = function(default_opts, cfg)
        assert(cfg == config, "opts function did not receive the config")
        default_opts.nested.right = 3
        return default_opts
    end,
})
assert(resolved.keep == 1 and resolved.nested.left == 2 and resolved.nested.right == 3, "opts function defaults failed")

local resolved_table = opts.resolve({
    _default_opts = { keep = 1, list = { 1, 2 } },
    opts = { list = { 9 } },
})
assert(
    resolved_table.keep == 1 and #resolved_table.list == 1 and resolved_table.list[1] == 9,
    "opts table merge failed"
)

print("vellum smoke ok")
vim.cmd("qa!")
