local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({
    preset = "minimal",
    extras = { "lang.python", "lang.rust" },
    plugins = false,
})

local config = require("vellum.config")
local state = require("vellum.state")

assert(config.preset == "minimal", "preset was not recorded")
assert(
    #config.treesitter_parsers == #config.presets.minimal.treesitter_parsers + 2,
    "extras did not append to the preset parser list"
)
assert(#config.extras == 3, "the lsp dependency was not recorded")
assert(vim.tbl_contains(config.extras, "lsp"), "lang.python did not pull in the lsp extra")
assert(vim.tbl_contains(config.extras, "lang.python"), "lang.python is missing")
assert(vim.tbl_contains(config.extras, "lang.rust"), "lang.rust is missing")

assert(state.lsp.pyright.enabled == true, "lang.python did not enable pyright")
assert(state.lsp.pyright.formatter[1] == "ruff", "lang.python did not carry the pyright formatter")
assert(state.lsp.pyright.setup.settings.pyright ~= nil, "lang.python did not carry the pyright setup")
assert(state.lsp.rust.enabled == true, "lang.rust did not enable rust")
assert(state.lsp["lua-language-server"] == nil, "an unrequested language extra was registered")

assert(vim.tbl_contains(config.treesitter_parsers, "python"), "lang.python parser is missing")
assert(vim.tbl_contains(config.treesitter_parsers, "rust"), "lang.rust parser is missing")
assert(vim.tbl_contains(config.extra_enabled_plugins, "rustaceanvim"), "lang.rust did not enable its plugin")
assert(state.plugins["rustaceanvim"] ~= nil, "rustaceanvim section is missing")
assert(state.plugins["flutter-tools"] == nil, "an unrequested language plugin was enabled")
assert(state.plugins["typst-preview"] == nil, "an unrequested language plugin was enabled")
assert(state.plugins["blink-cmp"] ~= nil, "the lsp extra did not enable blink-cmp")
assert(state.plugins.mason ~= nil, "the lsp extra did not enable mason")

local available = require("vellum.extras").available()
assert(#available == 13, "built-in extras registry should list all 13 extras")
local available_names = {}
for _, item in ipairs(available) do
    available_names[item.name] = true
end
assert(available_names["lsp"], "the lsp extra is missing from the registry")
assert(not available_names["vscode"], "the removed vscode extra is still in the registry")
for _, item in ipairs(available) do
    local ok, extra = pcall(require, "vellum.extras." .. item.name)
    assert(ok and type(extra) == "table", "built-in extra failed to load: " .. item.name)
end

print("vellum built-in extras ok")
vim.cmd("qa!")
