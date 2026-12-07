local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.forbid_install()

local modules = {
    "vellum",
    "vellum.loader",
    "vellum.loader.build",
    "vellum.loader.opts",
    "vellum.loader.triggers",
    "vellum.plugins.specs",
    "vellum.plugins.theme",
    "vellum.plugins.colorschemes",
    "vellum.commands.observability",
    "vellum.commands.terminal",
    "vellum.commands.misc",
    "vellum.commands.lifecycle",
    "vellum.ui.float",
    "vellum.ui.info",
    "vellum.ui.profile",
    "vellum.ui.pickers",
    "vellum.lsp",
    "vellum.health",
}
for _, module in ipairs(modules) do
    local ok, err = pcall(require, module)
    support.truthy(ok, ("require(%q) failed: %s"):format(module, tostring(err)))
end

local vellum = require("vellum")
local state = require("vellum.state")

support.eq(type(vellum.setup), "function", "require('vellum') has no setup()")
support.eq(next(state.plugins), nil, "requiring modules populated state.plugins")
support.eq(next(state.profile.plugins), nil, "requiring modules populated the plugin profile")

for _, name in ipairs({
    "VellumInfo",
    "VellumConfig",
    "VellumLsp",
    "VellumExtras",
    "VellumAbout",
    "VellumHealth",
    "VellumTerm",
    "VellumTokei",
    "VellumView",
    "VellumYank",
    "VellumRepeat",
    "LspInfo",
    "VellumColorscheme",
    "VellumProfile",
    "VellumUpdate",
    "VellumBuild",
    "VellumCheck",
    "VellumClean",
}) do
    support.eq(vim.fn.exists(":" .. name), 0, "require registered " .. name)
end

local group_ok = pcall(vim.api.nvim_get_autocmds, { group = "VellumPack" })
support.falsy(group_ok, "require created the VellumPack autocommand group")

support.finish("loader/side_effects")
