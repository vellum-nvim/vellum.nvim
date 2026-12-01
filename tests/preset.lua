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

for _, name in ipairs({ "dashboard", "transparent", "lualine", "tree", "ufo", "render-markdown" }) do
    assert(state.plugins[name] ~= nil, "preset plugin is missing: " .. name)
    assert(state.plugins[name].enabled == false, "preset did not disable: " .. name)
end

for _, name in ipairs({ "telescope", "treesitter", "blink-cmp", "which-key" }) do
    assert(state.plugins[name] ~= nil, "kept plugin is missing: " .. name)
    assert(state.plugins[name].enabled ~= false, "preset disabled a kept plugin: " .. name)
end

print("vellum preset ok")
vim.cmd("qa!")
