local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({ preset = "minimal" })

local config = require("vellum.config")
local state = require("vellum.state")

assert(config.preset == "minimal", "preset was not recorded")
assert(
    #config.treesitter_parsers == #config.presets.minimal.treesitter_parsers,
    "minimal preset did not replace the parser list"
)
for _, parser in ipairs(config.presets.minimal.treesitter_parsers) do
    assert(vim.tbl_contains(config.treesitter_parsers, parser), "missing minimal parser: " .. parser)
end

assert(#config.preset_plugins == 17, "minimal should enable 17 plugins")
assert(vim.tbl_count(state.plugins) == 17, "state.plugins should hold only the effective 17 sections")

for _, name in ipairs({
    "colorizer",
    "dashboard",
    "grug-far",
    "hop",
    "lualine",
    "neogit",
    "render-markdown",
    "scrollview",
    "transparent",
    "tree",
    "ufo",
    "winsep",
    "blink-cmp",
    "mason",
    "fidget",
}) do
    assert(state.plugins[name] == nil, "minimal should exclude: " .. name)
end

for _, name in ipairs({
    "autopairs",
    "better-escape",
    "gitsigns",
    "indent-blankline",
    "surround",
    "telescope",
    "todo-comments",
    "treesitter",
    "which-key",
    "tokyonight",
}) do
    assert(state.plugins[name] ~= nil, "kept plugin is missing: " .. name)
end

print("vellum preset ok")
vim.cmd("qa!")
