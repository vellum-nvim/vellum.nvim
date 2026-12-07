local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.forbid_install()

require("vellum").setup({
    extras = { "lang.python", "lang.lua", "lang.web" },
    plugins = false,
    lsp = {
        pyright = {
            formatter = "ruff",
        },
    },
})

local state = require("vellum.state")
local util = require("vellum.lsp.util")

support.falsy(pcall(require, "vellum.lsp.lsp"), "the old core LSP registry still exists")

local pyright = state.lsp.pyright
support.truthy(pyright ~= nil, "lang.python did not register pyright")
support.eq(pyright.enabled, true, "pyright is not enabled")
support.eq(util.formatters(pyright), { "ruff" }, "the user lsp override did not win")
support.truthy(pyright.setup.settings.pyright ~= nil, "pyright lost the setup table from lang.python")
support.eq(type(pyright.setup.on_attach), "function", "pyright lost its on_attach")

local lua_server = state.lsp["lua-language-server"]
support.truthy(lua_server ~= nil and lua_server.enabled == true, "lang.lua did not enable lua-language-server")
support.eq(lua_server.setup.settings.Lua.diagnostics.globals[1], "vim", "lua-language-server setup is incomplete")
support.eq(util.formatters(lua_server), { "stylua" }, "lua-language-server formatter is missing")

local emmylua = state.lsp.emmylua_ls
support.truthy(emmylua ~= nil and emmylua.enabled == false, "emmylua_ls should be available but disabled")

for _, name in ipairs({ "html-lsp", "css-lsp", "emmet-ls" }) do
    support.truthy(state.lsp[name] ~= nil and state.lsp[name].enabled == true, "lang.web did not enable " .. name)
end
local json = state.lsp["json-lsp"]
support.truthy(json ~= nil and json.enabled == false, "json-lsp should be available but disabled")
support.eq(util.formatters(json), { "prettier" }, "json-lsp formatter is missing")

support.falsy(state.lsp["typescript-language-server"], "an unrequested language extra was registered")
support.eq(util.package_name("ruff_format"), "ruff", "Mason alias resolution")
support.eq(#util.enabled_servers(state.lsp), 5, "enabled server count")
local expected_servers = vim.tbl_keys(state.lsp)
table.sort(expected_servers)
support.eq(util.servers(state.lsp), expected_servers, "servers() is not sorted")

-- The documented built-in registration count.
local all = require("vellum.extras").resolve({
    "lang.bash",
    "lang.c",
    "lang.csharp",
    "lang.flutter",
    "lang.go",
    "lang.lua",
    "lang.python",
    "lang.rust",
    "lang.tex",
    "lang.typescript",
    "lang.typst",
    "lang.web",
})
support.eq(vim.tbl_count(all.lsp), 16, "built-in LSP registration count")

support.finish("extras/lsp")
