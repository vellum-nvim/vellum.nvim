local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local config = require("vellum.config")
local state = require("vellum.state")
state.symbols = require("vellum.core.symbols")

local specs = require("vellum.plugins.specs").build(config, state)

for name, section in pairs(specs) do
    support.truthy(type(section) == "table", "section " .. name .. " is not a table")
    support.truthy(type(section[1]) == "string" and section[1] ~= "", "section " .. name .. " has no source")
    support.falsy(section.enabled ~= nil, "section " .. name .. " still has the removed enabled field")
end

for _, name in ipairs({
    "autopairs",
    "dashboard",
    "gitsigns",
    "lualine",
    "telescope",
    "treesitter",
    "which-key",
    "indent-blankline",
    "transparent",
    "tree",
}) do
    support.truthy(specs[name] ~= nil, "default section is missing: " .. name)
end

for _, name in ipairs({ "mason", "blink-cmp", "null-ls", "lspsaga", "trouble", "fidget" }) do
    support.truthy(specs[name] ~= nil, "LSP section is missing: " .. name)
end

for _, name in ipairs({ "flutter-tools", "rustaceanvim", "typst-preview" }) do
    support.truthy(specs[name] ~= nil, "language plugin section is missing: " .. name)
end

for _, family in ipairs(require("vellum.plugins.colorschemes").families) do
    local section = specs[family.name]
    support.truthy(section ~= nil, "colorscheme section is missing: " .. family.name)
    support.eq(section[1], family.repo, "colorscheme section source: " .. family.name)
    support.eq(section.lazy, true, "colorscheme sections must stay lazy: " .. family.name)
end

-- Heavy behavior lives in runtime modules, not in the declaration table.
support.eq(type(specs.autopairs.config), "function", "autopairs config is not delegated")
support.eq(type(specs.dashboard.config), "function", "dashboard config is not delegated")
support.eq(type(specs.neogit.config), "function", "neogit config is not delegated")
support.eq(type(specs.telescope.config), "function", "telescope config is not delegated")
support.eq(type(specs.tree.opts), "function", "tree opts are not delegated")
support.eq(type(specs.telescope.opts), "function", "telescope opts are not delegated")
support.eq(type(specs.treesitter.config), "function", "treesitter config is not delegated")

local telescope_opts = specs.telescope.opts()
support.truthy(telescope_opts.defaults ~= nil, "telescope defaults are missing")
support.truthy(telescope_opts.pickers.buffers.mappings.i["<M-v>"] ~= nil, "telescope split mapping is missing")
support.truthy(telescope_opts.extensions.fzf ~= nil, "telescope fzf extension is missing")

local tree_opts = specs.tree.opts()
support.eq(type(tree_opts.on_attach), "function", "nvim-tree on_attach is missing")
support.eq(tree_opts.view.width, 30, "nvim-tree default width changed")

support.eq(specs.treesitter.opts.ensure_installed, config.treesitter_parsers, "treesitter parser list")
support.eq(specs["indent-blankline"].event, "VellumLoad", "indent-blankline must not depend on a treesitter event")
support.eq(specs.mason.event, "VellumLoad", "Mason must not depend on the blink-cmp event")
local ibl_opts = specs["indent-blankline"].opts()
support.contains(ibl_opts.indent.highlight, "IblIndent", "indent-blankline loses its own highlight group")

-- Blink's icons come from the runtime symbol table built before specs.
local blink_icons = specs["blink-cmp"].opts.appearance.kind_icons
support.truthy(blink_icons ~= nil and blink_icons.Function ~= nil, "blink icons are missing")
support.eq(type(specs.transparent.init), "function", "transparent init is not delegated")
support.eq(type(specs.transparent.config), "function", "transparent config is not delegated")

support.finish("plugins/specs")
