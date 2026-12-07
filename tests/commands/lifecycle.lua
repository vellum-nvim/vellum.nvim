local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local stub = support.stub_pack()

require("vellum").setup({
    preset = "minimal",
    extras = { "lsp" },
    plugins = {
        mason = {
            config = function() end,
        },
        treesitter = {
            config = function() end,
        },
    },
})

local lifecycle = require("vellum.commands.lifecycle")

for _, name in ipairs({ "VellumProfile", "VellumUpdate", "VellumBuild", "VellumCheck", "VellumClean" }) do
    support.eq(vim.fn.exists(":" .. name), 2, name .. " is missing")
end

-- Orphans are installed packs that are neither managed nor active.
local original_get = vim.pack.get
local installed = {
    { spec = { name = "mason.nvim" }, path = "/managed", active = true },
    { spec = { name = "orphan-one" }, path = "/orphan-one", active = false },
    { spec = { name = "orphan-active" }, path = "/orphan-active", active = true },
    { spec = { name = "vellum.nvim" }, path = "/vellum", active = false },
}
vim.pack.get = function()
    return installed
end

local orphans = lifecycle.orphans()
support.eq(#orphans, 1, "orphan detection returned the wrong count")
support.eq(orphans[1].name, "orphan-one", "orphan detection returned the wrong plugin")
support.eq(orphans[1].path, "/orphan-one", "orphan detection lost the path")

local buf, win = lifecycle.show_orphans(orphans)
support.truthy(vim.api.nvim_win_is_valid(win), "the clean preview did not open")
local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
support.truthy(table.concat(lines, "\n"):find("orphan-one", 1, true) ~= nil, "the clean preview misses the orphan")
vim.api.nvim_win_close(win, true)
vim.api.nvim_buf_delete(buf, { force = true })

local original_del = vim.pack.del
local deleted = nil
vim.pack.del = function(names)
    deleted = names
end
support.truthy(lifecycle.clean(orphans, { confirm = false }), "clean() failed")
vim.pack.del = original_del
support.eq(deleted, { "orphan-one" }, "clean() removed the wrong pack")

vim.pack.get = original_get

-- The profile view opens immediately and renders the plugin table.
vim.cmd("VellumProfile")
local profile_buf = vim.api.nvim_get_current_buf()
local profile_win = vim.api.nvim_get_current_win()
support.truthy(vim.api.nvim_buf_is_valid(profile_buf), "the profile buffer is invalid")
local profile_lines = vim.api.nvim_buf_get_lines(profile_buf, 0, -1, false)
support.truthy(#profile_lines > 0, "the profile buffer is empty")
support.truthy(table.concat(profile_lines, "\n"):find("Startup Time", 1, true) ~= nil, "the profile lost its header")
vim.api.nvim_win_close(profile_win, true)

-- `VellumUpdate mason/parsers` resolves sections and loads them (H1 fix).
local configured = false
package.loaded["vellum.lsp.mason"] = {
    sync = function()
        configured = true
        return {}
    end,
}
support.truthy(require("vellum.loader").load("mason"), "the Mason section did not load")
local messages, restore_notify = support.capture_notify()
vim.cmd("VellumUpdate mason")
support.truthy(configured, "VellumUpdate mason did not reach the Mason sync")
for _, message in ipairs(messages) do
    support.falsy(
        message.message:find("Mason sync skipped", 1, true) ~= nil,
        "VellumUpdate mason still skips a registered section"
    )
end
restore_notify()
package.loaded["vellum.lsp.mason"] = nil

stub.restore()
support.finish("commands/lifecycle")
