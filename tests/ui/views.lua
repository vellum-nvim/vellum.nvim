local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.forbid_install()

require("vellum").setup({ plugins = false })

local config = require("vellum.config")
local loader = require("vellum.loader")
local state = require("vellum.state")

local info_lines = require("vellum.ui.info").lines()
support.truthy(#info_lines > 0, "VellumInfo has no content")
support.truthy(table.concat(info_lines, "\n"):find("Vellum", 1, true) ~= nil, "VellumInfo does not name Vellum")
support.truthy(
    table.concat(info_lines, "\n"):find("not managed in this session", 1, true) ~= nil,
    "info misses the plugin state"
)

local view = require("vellum.ui.config_view")
local view_lines = view.lines()
support.truthy(#view_lines > 0, "VellumConfig has no content")
local snapshot = view.snapshot()
support.truthy(snapshot.preset == "full", "the config snapshot lost the preset")
support.contains(snapshot.preset_plugins, "telescope", "the config snapshot lost preset_plugins")
support.eq(#snapshot.colorschemes, 21, "the config snapshot lost colorschemes")
support.truthy(snapshot.plugins.telescope ~= nil, "the config snapshot lost the plugin table")
support.falsy(snapshot.plugins.__internal, "the config snapshot exposes an internal key")

local lsp_lines = require("vellum.ui.lsp_info").lines()
support.truthy(#lsp_lines > 0, "VellumLsp has no content")
support.truthy(table.concat(lsp_lines, "\n"):find("Enabled (0)", 1, true) ~= nil, "VellumLsp has no empty state")

local extras_lines = require("vellum.extras").lines()
support.truthy(#extras_lines > 0, "VellumExtras has no content")
support.truthy(
    table.concat(extras_lines, "\n"):find("Available (13)", 1, true) ~= nil,
    "VellumExtras lost the registry"
)

local counts = loader.counts()
support.eq(counts.total, 29, "loader counts lost the full preset")
support.eq(counts.enabled, 29, "loader counts lost enabled plugins")
support.eq(counts.loaded, 0, "loader counts expected no loaded plugins")
support.eq(counts.failed, 0, "loader counts expected no failures")
support.eq(next(state.profile.plugins), nil, "the profile was populated with plugins = false")

require("vellum.ui.config_view").show()
local config_buf = vim.api.nvim_get_current_buf()
support.eq(vim.bo[config_buf].filetype, "lua", "the config buffer is not Lua")
support.eq(vim.api.nvim_get_option_value("modifiable", { buf = config_buf }), false, "the config buffer is writable")
vim.cmd("close")

support.truthy(config.preset_plugins[1] ~= nil, "the config preset list is empty")
support.truthy(vim.g.mapleader ~= nil, "the leader was not set")

-- The pickers degrade quietly when Telescope is not installed.
local pickers = require("vellum.ui.pickers")
support.truthy(pcall(pickers.select_colorscheme), "select_colorscheme failed without Telescope")
support.truthy(pcall(pickers.view_configuration), "view_configuration failed without Telescope")

support.finish("ui/views")
