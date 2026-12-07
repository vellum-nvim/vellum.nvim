vim.g.vscode = true
vim.g.vscode_clipboard = { name = "vscode" }

local notified = false
package.loaded["vscode"] = {
    notify = function()
        notified = true
    end,
}

local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local stub = support.stub_pack()

local profile = require("vellum.vscode")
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

support.eq(config.preset, "vscode", "the profile did not select the vscode preset")
support.eq(#config.preset_plugins, 4, "the vscode preset should enable four plugins")
support.eq(vim.tbl_count(state.plugins), 5, "the profile should enable four preset plugins plus the user section")
support.eq(#config.extras, 0, "the profile should not resolve extras")

for _, name in ipairs({ "autopairs", "grug-far", "hop", "surround", "demo" }) do
    support.truthy(state.plugins[name] ~= nil, "the profile is missing " .. name)
end
for _, name in ipairs({ "telescope", "treesitter", "lualine", "dashboard", "blink-cmp", "mason" }) do
    support.falsy(state.plugins[name] ~= nil, "the profile should exclude " .. name)
end
support.eq(next(state.lsp), nil, "the profile should not register LSP servers")

-- VS Code loads the observability command set only.
for _, name in ipairs({ "VellumInfo", "VellumConfig", "VellumLsp", "VellumExtras", "VellumAbout", "VellumHealth" }) do
    support.eq(vim.fn.exists(":" .. name), 2, name .. " is missing from the VS Code profile")
end
for _, name in ipairs({ "VellumTerm", "VellumTokei", "VellumUpdate", "VellumProfile", "VellumCheck", "LspInfo" }) do
    support.eq(vim.fn.exists(":" .. name), 0, name .. " should not be registered in VS Code")
end

support.falsy(state.keymap.lazygit, "lazygit should be removed in VS Code")
support.falsy(state.keymap.open_terminal, "open_terminal should be removed in VS Code")
support.falsy(state.keymap.vertical_terminal, "vertical_terminal should be removed in VS Code")
support.falsy(state.keymap.horizontal_terminal, "horizontal_terminal should be removed in VS Code")
support.falsy(state.keymap.close_terminal, "close_terminal should be removed in VS Code")
support.falsy(state.keymap.plugin_profile, "the profile mapping should be removed in VS Code")
support.truthy(
    state.keymap.toggle_terminal[3]:find("workbench.action.terminal.toggleTerminal", 1, true) ~= nil,
    "toggle_terminal does not call VS Code"
)
support.truthy(
    state.keymap.format_buffer[3]:find("editor.action.formatDocument", 1, true) ~= nil,
    "format_buffer does not call VS Code"
)
support.eq(state.keymap.open_all_folds[2], "zR", "the zR mapping was not registered")
support.truthy(
    state.keymap.open_all_folds[3]:find("editor.unfoldAll", 1, true) ~= nil,
    "the zR mapping does not call VS Code"
)
support.truthy(vim.fn.maparg(" lf", "n") ~= "", "<leader>lf was not mapped")
support.truthy(vim.fn.maparg(" xu", "n") ~= "", "the user keymap was not applied")
support.truthy(vim.fn.maparg(" ul", "n") == "", "the profile keymap is still mapped")

support.truthy(vim.deep_equal(vim.g.clipboard, vim.g.vscode_clipboard), "the VS Code clipboard was not installed")
support.truthy(vim.notify == package.loaded["vscode"].notify, "the VS Code notify function was not installed")
support.falsy(notified, "vim.notify was called during setup")

support.eq(vim.o.number, false, "the standalone UI options were applied in VS Code")
support.eq(vim.o.relativenumber, false, "the standalone UI options were applied in VS Code")
support.eq(vim.o.termguicolors, false, "the standalone UI options were applied in VS Code")

stub.restore()
support.finish("commands/vscode")
