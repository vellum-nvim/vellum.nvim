local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({
    extras = { "lsp" },
    plugins = {
        ["blink-cmp"] = {
            opts = { snippets = { preset = "luasnip" } },
        },
        ["render-markdown"] = {
            "MeanderingProgrammer/render-markdown.nvim",
            replace = true,
            opts = { replaced = true },
        },
        telescope = {
            priority = 7,
        },
        demo = {
            "owner/demo",
            opts = { enabled = true },
        },
    },
})

local state = require("vellum.state")

local blink = state.plugins["blink-cmp"]
assert(blink ~= nil, "blink-cmp section is missing")
assert(blink.opts.snippets.preset == "luasnip", "user opts did not override the default")
assert(blink.opts.appearance.kind_icons ~= nil, "default blink opts were lost during merge")
assert(blink.opts.completion ~= nil, "default completion opts were lost during merge")

local markdown = state.plugins["render-markdown"]
assert(markdown ~= nil, "render-markdown section is missing")
assert(markdown[1] == "MeanderingProgrammer/render-markdown.nvim", "replacement source is missing")
assert(markdown.opts.link == nil, "replace = true kept default opts")
assert(markdown.opts.replaced == true, "replacement opts are missing")

assert(state.plugins.telescope.priority == 7, "a field-only section override did not apply")
assert(state.plugins.telescope.cmd == "Telescope", "field-only merge lost the default cmd")

assert(state.plugins.demo ~= nil, "new plugin section is missing")
assert(state.plugins.demo.opts.enabled == true, "new plugin opts are missing")

print("vellum merge ok")
vim.cmd("qa!")
