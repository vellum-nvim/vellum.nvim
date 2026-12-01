local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)
vim.opt.rtp:prepend(vim.fs.joinpath(root, "tests", "fixtures"))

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

assert(vim.fn.exists(":VellumExtras") == 2, "VellumExtras command is missing")
assert(#config.extras == 1 and config.extras[1] == "lang.demo", "extra was not recorded")
assert(config.lsp.pyright.enabled == false, "user lsp override did not win over the extra")
assert(config.lsp.texlab.enabled == true, "extra lsp server was not enabled")
assert(vim.tbl_contains(config.treesitter_parsers, "zig"), "extra parser was not appended")

assert(state.plugins.demo ~= nil, "extra plugin section is missing")
assert(state.plugins.demo.opts.extra == true, "extra plugin opts are missing")
assert(state.plugins.demo.opts.user == true, "user plugin opts did not merge over the extra")
assert(state.plugins.dashboard.enabled == false, "extra disabled_plugins did not apply")

assert(config.groups.x == "+extra", "extra which-key group is missing")
assert(state.keymap.demo_map ~= nil, "extra keymap is missing")
assert(state.keymap.user_map ~= nil, "user keymap is missing")

local lines = require("vellum.extras").lines()
assert(vim.tbl_contains(lines, "  lang.demo"), "VellumExtras does not list the enabled extra")
local has_description = false
for _, line in ipairs(lines) do
    if line:find("Demo extra used by the test suite", 1, true) ~= nil then
        has_description = true
        break
    end
end
assert(has_description, "VellumExtras does not list the available extra")

print("vellum extras ok")
vim.cmd("qa!")
