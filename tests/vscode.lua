vim.g.vscode = true
vim.g.vscode_clipboard = { name = "vscode" }

local notified = false
package.loaded["vscode"] = {
    notify = function()
        notified = true
    end,
}

local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

local profile = require("vellum.vscode")
assert(profile.setup ~= nil, "vellum.vscode has no setup()")

profile.setup({
    plugins = {
        demo = {
            "owner/demo",
            opts = { demo = true },
        },
    },
    keymaps = {
        user_map = { "n", "<leader>xu", "<Cmd>echo 'user'<CR>" },
    },
})

local config = require("vellum.config")
local state = require("vellum.state")

assert(config.preset == "vscode", "the profile did not select the vscode preset")
assert(#config.preset_plugins == 4, "the vscode preset should enable four plugins")
assert(vim.tbl_count(state.plugins) == 5, "the profile should enable four preset plugins plus the user section")
assert(#config.extras == 0, "the profile should not resolve extras")

for _, name in ipairs({ "autopairs", "grug-far", "hop", "surround", "demo" }) do
    assert(state.plugins[name] ~= nil, "the profile is missing " .. name)
end
for _, name in ipairs({ "telescope", "treesitter", "lualine", "dashboard", "blink-cmp", "mason" }) do
    assert(state.plugins[name] == nil, "the profile should exclude " .. name)
end
assert(next(state.lsp) == nil, "the profile should not register LSP servers")
assert(config.disabled_features == nil, "the profile should not use feature switches")

assert(state.keymap.lazygit == nil, "lazygit should be removed in VS Code")
assert(state.keymap.open_terminal == nil, "open_terminal should be removed in VS Code")
assert(state.keymap.vertical_terminal == nil, "vertical_terminal should be removed in VS Code")
assert(state.keymap.horizontal_terminal == nil, "horizontal_terminal should be removed in VS Code")
assert(state.keymap.close_terminal == nil, "close_terminal should be removed in VS Code")
assert(
    state.keymap.toggle_terminal[3]:find("workbench.action.terminal.toggleTerminal", 1, true) ~= nil,
    "toggle_terminal does not call VS Code"
)
assert(
    state.keymap.format_buffer[3]:find("editor.action.formatDocument", 1, true) ~= nil,
    "format_buffer does not call VS Code"
)
assert(state.keymap.open_all_folds[2] == "zR", "the zR mapping was not registered")
assert(state.keymap.open_all_folds[3]:find("editor.unfoldAll", 1, true) ~= nil, "the zR mapping does not call VS Code")
assert(vim.fn.maparg(" lf", "n") ~= "", "<leader>lf was not mapped")
assert(vim.fn.maparg(" xu", "n") ~= "", "the user keymap was not applied")

assert(vim.deep_equal(vim.g.clipboard, vim.g.vscode_clipboard), "the VS Code clipboard was not installed")
assert(vim.notify == package.loaded["vscode"].notify, "the VS Code notify function was not installed")
assert(notified == false, "vim.notify was called during setup")

assert(vim.o.number == false, "the standalone UI options were applied in VS Code")
assert(vim.o.relativenumber == false, "the standalone UI options were applied in VS Code")
assert(vim.o.termguicolors == false, "the standalone UI options were applied in VS Code")

print("vellum vscode profile ok")
vim.cmd("qa!")
