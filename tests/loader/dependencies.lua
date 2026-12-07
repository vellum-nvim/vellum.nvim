local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local stub = support.stub_pack()

require("vellum").setup({
    preset = "vscode",
    plugins = {
        dep_owner = {
            "owner/dep-owner",
            event = "User VellumDepTest",
            dependencies = { "owner/shared" },
            config = function() end,
        },
        shared_section = {
            "owner/shared",
            lazy = true,
        },
    },
})

local loader = require("vellum.loader")
local state = require("vellum.state")

-- `dep_owner` is registered before `shared_section`, so its dependency is
-- promoted into the section spec instead of producing a second pack.
support.eq(loader.pack_name("shared_section"), "shared", "the promoted pack is not mapped to its section")
support.eq(state.profile.dependencies.shared, nil, "a promoted dependency still counts as a dependency")
support.eq(state.profile.plugins.shared, nil, "the dependency placeholder survived the promotion")
support.eq(state.profile.plugins.shared_section, "not loaded", "the promoted section lost its profile entry")
support.eq(loader.counts().total, vim.tbl_count(state.plugins), "promotion changed the plugin count")

local matching = 0
for _, spec in ipairs(stub.specs) do
    if spec.src:find("owner/shared", 1, true) then
        matching = matching + 1
        support.eq(spec.data.section, "shared_section", "the promoted spec is not section-keyed")
        support.falsy(spec.data.is_dependency, "the promoted spec is still marked as a dependency")
    end
end
support.eq(matching, 1, "the shared repository was registered twice")

local before = #stub.packadds
vim.api.nvim_exec_autocmds("User", { pattern = "VellumDepTest" })
support.contains(stub.packadds, "shared", "loading the dependent section did not packadd its dependency")
support.truthy(#stub.packadds > before, "loading the dependent section did not packadd anything")

stub.restore()
support.finish("loader/dependencies")
