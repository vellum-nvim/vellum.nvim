local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local registry = require("vellum.extras.registry")
support.eq(type(registry), "table", "the extras registry is not a table")

local registered = {}
for _, entry in ipairs(registry) do
    support.truthy(type(entry.name) == "string" and entry.name ~= "", "a registry entry has no name")
    support.falsy(registered[entry.name], "duplicate registry entry: " .. entry.name)
    registered[entry.name] = true
    support.truthy(type(entry.description) == "string" and entry.description ~= "", "registry entry has no description")
end

local found = {}
local files = vim.fn.glob(support.root .. "/lua/vellum/extras/**/*.lua", false, true)
for _, file in ipairs(files) do
    local relative = file:gsub("\\", "/"):match("lua/vellum/extras/(.+)$")
    if relative ~= nil and relative ~= "init.lua" and relative ~= "registry.lua" then
        local name = relative:gsub("%.lua$", ""):gsub("/", "."):gsub("%.init$", "")
        found[name] = true
        support.truthy(registered[name] == true, "extra module is missing from the registry: " .. name)
    end
end

for name in pairs(registered) do
    support.truthy(found[name] == true, "registry entry has no module: " .. name)
end

-- Every built-in extra module must load.
for name in pairs(found) do
    local ok, extra = pcall(require, "vellum.extras." .. name)
    support.truthy(ok and type(extra) == "table", "built-in extra failed to load: " .. name)
end

support.finish("extras/registry")
