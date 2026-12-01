local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({
    preset = "minimal",
    extras = { "lang.python", "lang.rust" },
})

local config = require("vellum.config")
local state = require("vellum.state")

assert(config.preset == "minimal", "preset was not recorded")
assert(
    #config.treesitter_parsers == #config.presets.minimal.treesitter_parsers + 2,
    "extras did not append to the preset parser list"
)
assert(#config.extras == 2, "built-in extras were not recorded")
assert(vim.tbl_contains(config.extras, "lang.python"), "lang.python is missing")
assert(vim.tbl_contains(config.extras, "lang.rust"), "lang.rust is missing")
assert(state.lsp.pyright.enabled == true, "lang.python did not enable pyright")
assert(state.lsp.rust.enabled == true, "lang.rust did not enable rust")
assert(vim.tbl_contains(config.treesitter_parsers, "python"), "lang.python parser is missing")
assert(vim.tbl_contains(config.treesitter_parsers, "rust"), "lang.rust parser is missing")

local available = require("vellum.extras").available()
assert(#available == 12, "built-in extras registry should list all 12 extras")
for _, item in ipairs(available) do
    local ok, extra = pcall(require, "vellum.extras." .. item.name)
    assert(ok and type(extra) == "table", "built-in extra failed to load: " .. item.name)
end

print("vellum built-in extras ok")
vim.cmd("qa!")
