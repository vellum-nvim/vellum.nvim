local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.prepend_fixtures()

local stub = support.stub_pack()

require("vellum").setup({
    extras = { "lang.demo" },
    lsp = {
        pyright = { enabled = false },
    },
    plugins = {
        demo = {
            opts = { user = true },
        },
    },
    keymaps = {
        user_map = { "n", "<leader>xu", "<Cmd>echo 'user'<CR>" },
    },
})

local config = require("vellum.config")
local state = require("vellum.state")

support.eq(config.extras, { "lang.demo" }, "extra name was not recorded")
support.eq(config.lsp.pyright.enabled, false, "user lsp override did not win over the extra")
support.eq(config.lsp.texlab.enabled, true, "extra lsp registration is missing")
support.contains(config.treesitter_parsers, "zig", "extra parser was not appended")

support.truthy(state.plugins.demo ~= nil, "extra plugin section is missing")
support.eq(state.plugins.demo.opts.extra, true, "extra plugin opts are missing")
support.eq(state.plugins.demo.opts.user, true, "user plugin opts did not merge over the extra")
support.falsy(state.plugins.dashboard, "extra disabled_plugins did not apply")

support.eq(config.groups.x, "+extra", "extra which-key group is missing")
support.truthy(state.keymap.demo_map ~= nil, "extra keymap is missing")
support.truthy(state.keymap.user_map ~= nil, "user keymap is missing")

local lines = require("vellum.extras").lines()
support.contains(lines, "  lang.demo", "VellumExtras does not list the enabled extra")
local described = false
for _, line in ipairs(lines) do
    if line:find("Demo extra used by the test suite", 1, true) then
        described = true
        break
    end
end
support.truthy(described, "VellumExtras does not show the fixture description")

stub.restore()
support.finish("extras/fixtures")
