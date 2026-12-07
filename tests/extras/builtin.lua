local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.forbid_install()

require("vellum").setup({
    preset = "minimal",
    extras = { "lang.python", "lang.rust" },
    plugins = false,
})

local config = require("vellum.config")
local state = require("vellum.state")

support.eq(config.preset, "minimal", "preset was not recorded")
support.eq(#config.extras, 3, "the lsp dependency was not recorded")
support.contains(config.extras, "lsp", "lang.python did not pull in the lsp extra")
support.contains(config.extras, "lang.python", "lang.python is missing")
support.contains(config.extras, "lang.rust", "lang.rust is missing")

support.eq(state.lsp.pyright.enabled, true, "lang.python did not enable pyright")
support.eq(state.lsp.pyright.formatter[1], "ruff", "lang.python did not carry the pyright formatter")
support.truthy(state.lsp.pyright.setup.settings.pyright ~= nil, "lang.python did not carry the pyright setup")
support.eq(state.lsp.rust.enabled, true, "lang.rust did not enable rust")
support.falsy(state.lsp["lua-language-server"], "an unrequested language extra was registered")

support.contains(config.treesitter_parsers, "python", "lang.python parser is missing")
support.contains(config.treesitter_parsers, "rust", "lang.rust parser is missing")
support.contains(config.extra_enabled_plugins, "rustaceanvim", "lang.rust did not enable its plugin")
support.truthy(state.plugins.rustaceanvim ~= nil, "rustaceanvim section is missing")
support.falsy(state.plugins["flutter-tools"], "an unrequested language plugin was enabled")
support.falsy(state.plugins["typst-preview"], "an unrequested language plugin was enabled")
support.truthy(state.plugins["blink-cmp"] ~= nil, "the lsp extra did not enable blink-cmp")
support.truthy(state.plugins.mason ~= nil, "the lsp extra did not enable mason")
support.truthy(state.plugins["null-ls"] ~= nil, "the lsp extra did not enable null-ls")

local available = require("vellum.extras").available()
support.eq(#available, 13, "the built-in extras registry should list all 13 extras")
local available_names = {}
for _, item in ipairs(available) do
    available_names[item.name] = true
end
support.truthy(available_names["lsp"], "the lsp extra is missing from the registry")
support.falsy(available_names["vscode"], "the removed vscode extra is still in the registry")
for _, item in ipairs(available) do
    local ok, extra = pcall(require, "vellum.extras." .. item.name)
    support.truthy(ok and type(extra) == "table", "built-in extra failed to load: " .. item.name)
end

support.finish("extras/builtin")
