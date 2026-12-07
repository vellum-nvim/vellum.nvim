local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local stub = support.stub_pack()
support.write_checkout_file(stub.base, "fake-theme", "colors/fakedream.vim", "hi clear\n")

local messages, restore_notify = support.capture_notify()

local mason_configured = false
local treesitter_configured = false

require("vellum").setup({
    preset = "minimal",
    extras = { "lsp" },
    plugins = {
        mason = {
            config = function()
                mason_configured = true
            end,
        },
        treesitter = {
            config = function()
                treesitter_configured = true
            end,
        },
        fake_theme = {
            "owner/fake-theme",
            lazy = true,
        },
    },
})

local loader = require("vellum.loader")
local state = require("vellum.state")

-- The section name is the public identity; the pack name never leaks into it.
support.eq(loader.pack_name("mason"), "mason.nvim", "section -> pack mapping")
support.eq(loader.pack_name("treesitter"), "nvim-treesitter", "section -> pack mapping")
support.eq(loader.pack_name("fake_theme"), "fake-theme", "section -> pack mapping")
support.truthy(loader.is_configured("mason"), "mason is not configured")
support.truthy(loader.is_registered("mason"), "mason is not registered")
support.falsy(loader.is_registered("mason.nvim"), "the loader still registers the pack name")
support.contains(loader.sections(), "mason", "loader.sections() lost mason")
support.contains(loader.pack_names(), "mason.nvim", "loader.pack_names() lost the Mason pack")
support.contains(loader.pack_names(), "nvim-treesitter", "loader.pack_names() lost the treesitter pack")

-- Colorscheme discovery records the section, not the pack.
support.eq(state.colorscheme_plugins.fakedream, "fake_theme", "colors/ discovery is not section-keyed")

-- Top-level specs sort before dependency specs.
local seen_dependency = false
for _, spec in ipairs(stub.specs) do
    if spec.data.is_dependency then
        seen_dependency = true
    elseif seen_dependency then
        error("a top-level spec sorts after a dependency spec")
    end
end

local mason_spec = support.spec_of(stub, "mason")
support.truthy(mason_spec ~= nil, "the mason spec is missing")
support.eq(mason_spec.data.section, "mason", "the mason spec has no section id")
support.truthy(mason_spec.data.is_dependency == nil, "the mason section is marked as a dependency")

-- `:VellumUpdate` must use pack names.
local update_names = require("vellum.commands.lifecycle").plugin_names()
support.contains(update_names, "mason.nvim", "update names lost the Mason pack")
support.falsy(vim.tbl_contains(update_names, "mason"), "update names contain the section name")
support.contains(update_names, "nvim-treesitter", "update names lost the treesitter pack")

local original_update = vim.pack.update
local updated = nil
vim.pack.update = function(names)
    updated = names
end
vim.cmd("VellumUpdate plugins")
vim.pack.update = original_update
support.truthy(updated ~= nil, "VellumUpdate plugins did not call vim.pack.update")
support.contains(updated, "mason.nvim", "vim.pack.update received section names")
support.falsy(vim.tbl_contains(updated, "mason"), "vim.pack.update received a section name")

-- The H1 bug: `VellumUpdate mason/parsers` resolves the section and loads it.
for index = #messages, 1, -1 do
    messages[index] = nil
end
vim.cmd("VellumUpdate mason")
support.truthy(mason_configured, "the Mason section config did not run")
for _, message in ipairs(messages) do
    support.falsy(
        message.message:find("Mason sync skipped", 1, true) ~= nil,
        "the Mason sync still reports a not-registered section"
    )
end
local loaded_message = false
for _, message in ipairs(messages) do
    if message.message:find("Mason loaded", 1, true) then
        loaded_message = true
    end
end
support.truthy(loaded_message, "the Mason sync did not load the section")

for index = #messages, 1, -1 do
    messages[index] = nil
end
vim.cmd("VellumUpdate parsers")
support.truthy(treesitter_configured, "the treesitter section config did not run")
for _, message in ipairs(messages) do
    support.falsy(
        message.message:find("parser sync skipped", 1, true) ~= nil,
        "the parser sync still reports a not-registered section"
    )
end

-- Dependency repositories are loaded but never counted as configured plugins.
local counts = loader.counts()
support.eq(counts.total, vim.tbl_count(state.plugins), "loader counts lost a configured section")
support.truthy(#loader.pack_names() > counts.total, "dependency packs leak into the plugin counts")
support.truthy(next(state.profile.dependencies) ~= nil, "dependency bookkeeping is empty")

-- Loading a lazy colorscheme pack does not run its config.
local before_packadds = #stub.packadds
support.truthy(loader.packadd("fake_theme"), "loader.packadd() failed")
support.eq(#stub.packadds, before_packadds + 1, "loader.packadd() did not packadd")
support.eq(stub.packadds[#stub.packadds], "fake-theme", "loader.packadd() used the wrong pack")
support.eq(state.profile.plugins.fake_theme, "loaded", "packadd did not mark the section loaded")

restore_notify()
stub.restore()

support.finish("loader/identity")
