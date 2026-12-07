local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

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

assert(not pcall(require, "vellum.lsp.lsp"), "the core LSP registry still exists")

local pyright = state.lsp.pyright
assert(pyright ~= nil, "lang.python did not register pyright")
assert(pyright.enabled == true, "pyright is not enabled")
assert(pyright.formatter == "ruff", "the user lsp override did not win")
assert(pyright.setup.settings.pyright ~= nil, "pyright lost the setup table from lang.python")
assert(type(pyright.setup.on_attach) == "function", "pyright lost its on_attach")

local lua_server = state.lsp["lua-language-server"]
assert(lua_server ~= nil and lua_server.enabled == true, "lang.lua did not enable lua-language-server")
assert(lua_server.setup.settings.Lua.diagnostics.globals[1] == "vim", "lua-language-server setup is incomplete")
assert(lua_server.formatter == "stylua", "lua-language-server formatter is missing")
local emmylua = state.lsp.emmylua_ls
assert(emmylua ~= nil and emmylua.enabled == false, "emmylua_ls should be available but disabled")

for _, name in ipairs({ "html-lsp", "css-lsp", "emmet-ls" }) do
    assert(state.lsp[name] ~= nil and state.lsp[name].enabled == true, "lang.web did not enable " .. name)
end
local json = state.lsp["json-lsp"]
assert(json ~= nil and json.enabled == false and json.formatter == "prettier", "json-lsp registration is wrong")

assert(state.lsp["typescript-language-server"] == nil, "an unrequested language extra was registered")

print("vellum lsp registry ok")
vim.cmd("qa!")
