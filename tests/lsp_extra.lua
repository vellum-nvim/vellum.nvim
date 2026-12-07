local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({
    extras = { "lsp", "lang.flutter" },
    plugins = false,
})

local state = require("vellum.state")

for _, name in ipairs({ "mason", "blink-cmp", "null-ls", "lspsaga", "trouble", "fidget" }) do
    assert(state.plugins[name] ~= nil, "the lsp extra did not enable " .. name)
end
assert(state.plugins["flutter-tools"] ~= nil, "lang.flutter did not enable flutter-tools")
assert(state.plugins["rustaceanvim"] == nil, "an unrequested language plugin was enabled")
assert(state.plugins["typst-preview"] == nil, "an unrequested language plugin was enabled")
assert(state.lsp.flutter.enabled == true, "lang.flutter did not enable its server")
assert(state.lsp.flutter.managed_by_plugin == true, "the flutter server lost managed_by_plugin")

local pack_add = vim.pack.add
local pack_get = vim.pack.get
vim.pack.add = function() end
vim.pack.get = function()
    return {}
end

local names = require("vellum.plugins.pack").build_names()
assert(vim.tbl_contains(names, "blink-cmp"), "blink-cmp is not a build target with the lsp extra")

vim.pack.add = pack_add
vim.pack.get = pack_get

print("vellum lsp extra ok")
vim.cmd("qa!")
