local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)
vim.opt.rtp:prepend(vim.fs.joinpath(root, "tests", "fixtures"))

local vellum = require("vellum")

-- A failed setup() must leave the session retryable.
local failed = pcall(vellum.setup, { treesitter_parsers = "not-a-list" })
assert(failed == false, "setup() accepted an invalid treesitter_parsers value")
vellum.setup({ plugins = false })

local state = require("vellum.state")
local utils = require("vellum.core.utils")

-- :VellumRepeat accepts a count prefix.
local hits = 0
vim.api.nvim_create_user_command("VellumTestHit", function()
    hits = hits + 1
end, {})
vim.cmd("VellumRepeat 4 VellumTestHit")
assert(hits == 4, ":VellumRepeat ignored the count")

-- Concurrent utils.system callbacks keep their own results.
local function echo(text)
    if utils.is_windows then
        return { "cmd", "/c", "echo " .. text }
    end
    return { "sh", "-c", "echo " .. text }
end

local results = {}
utils.system(echo("first"), { text = true }, function(out)
    results.first = vim.trim(out.stdout or "")
end)
utils.system(echo("second"), { text = true }, function(out)
    results.second = vim.trim(out.stdout or "")
end)
assert(
    vim.wait(5000, function()
        return results.first ~= nil and results.second ~= nil
    end),
    "utils.system callbacks did not both run"
)
assert(results.first == "first", "the first utils.system result was mixed up: " .. tostring(results.first))
assert(results.second == "second", "the second utils.system result was mixed up: " .. tostring(results.second))

-- Dependency repositories are not counted as configured plugins.
local saved_plugins = state.profile.plugins
local saved_dependencies = state.profile.dependencies
state.profile.plugins = {
    alpha = "loaded",
    dependency = "loaded",
    beta = "disabled",
}
state.profile.dependencies = { dependency = true }
local counts = require("vellum.info").plugin_counts()
assert(counts.total == 2, ("plugin_counts counted dependencies (%d)"):format(counts.total))
assert(counts.loaded == 1, "plugin_counts lost the loaded plugin")
assert(counts.disabled == 1, "plugin_counts lost the disabled plugin")
state.profile.plugins = saved_plugins
state.profile.dependencies = saved_dependencies

-- A missing extra is skipped; an extra that exists but fails to load is an error.
local extras = require("vellum.extras")
local missing = extras.resolve({ "lang.missing" })
assert(#missing.names == 0, "a missing extra should be skipped")
local broken_ok = pcall(extras.resolve, { "lang.broken" })
assert(not broken_ok, "a broken extra should raise an error instead of looking unknown")

-- Internal dependency keys never reach :VellumConfig.
state.plugins.__internal = { "owner/hidden" }
local snapshot = require("vellum.config_view").snapshot()
assert(snapshot.plugins.__internal == nil, "config_view leaked an internal plugin key")
state.plugins.__internal = nil

print("vellum runtime ok")
vim.cmd("qa!")
