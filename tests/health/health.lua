local support = dofile("tests/support/init.lua")
support.prepend_rtp()
support.forbid_install()

require("vellum").setup({ plugins = false })

local health = require("vellum.health")
support.truthy(
    pcall(function()
        health.check()
    end),
    "checkhealth failed with no LSP registrations"
)

local prerequisites = require("vellum.health.prerequisites")
support.truthy(
    pcall(function()
        prerequisites.check()
    end),
    "the prerequisite check failed"
)

local state = require("vellum.state")
state.lsp = {
    pyright = { enabled = true, formatter = { "ruff" } },
    rust = { enabled = true },
}
support.truthy(
    pcall(function()
        health.check()
    end),
    "checkhealth failed with enabled servers"
)

local version = require("vellum.version")
support.truthy(version.root() ~= nil, "the Vellum root was not found")
support.eq(require("vellum.loader").counts().failed, 0, "a plugin is reported as failed")

support.finish("health/health")
