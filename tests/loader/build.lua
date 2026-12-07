local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local built = false
local stub = support.stub_pack({ skip_sections = { test_uninstalled = true } })

require("vellum").setup({
    preset = "minimal",
    plugins = {
        test_build = {
            "owner/test-build",
            event = "User VellumBuildTest",
            build = function()
                built = true
            end,
        },
        test_uninstalled = {
            "owner/test-uninstalled",
            event = "User VellumBuildTest",
            build = function() end,
        },
    },
})

local loader = require("vellum.loader")

local names = loader.build_names()
support.contains(names, "test_build", "build_names() lost the custom build section")
support.contains(names, "treesitter", "build_names() lost treesitter")
support.contains(names, "test_uninstalled", "build_names() lost the configured but uninstalled section")
support.falsy(vim.tbl_contains(names, "telescope"), "build_names() lists a section without a build step")

local completion = vim.fn.getcompletion("VellumBuild ", "cmdline")
support.contains(completion, "test_build", "VellumBuild completion lost the custom section")

local ok, err = loader.build("test_build")
support.truthy(ok, "build() failed for a valid section: " .. tostring(err))
support.truthy(built, "the build function did not run")
support.contains(stub.packadds, "test-build", "build() did not packadd the section")

local missing_ok, missing_err = loader.build("test_uninstalled")
support.falsy(missing_ok, "build() accepted a section that is not installed")
support.truthy(tostring(missing_err):find("is not installed", 1, true) ~= nil, "the install error is unclear")

local no_build_ok, no_build_err = loader.build("telescope")
support.falsy(no_build_ok, "build() accepted a section without a build step")
support.truthy(tostring(no_build_err):find("has no build step", 1, true) ~= nil, "the no-build error is unclear")

local unknown_ok, unknown_err = loader.build("not_a_section")
support.falsy(unknown_ok, "build() accepted an unknown section")
support.truthy(tostring(unknown_err):find("unknown plugin", 1, true) ~= nil, "the unknown-section error is unclear")

support.finish("loader/build")
