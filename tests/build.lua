local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({ plugins = false })

-- Keep the loader from touching the real plugin installation.
local pack_add = vim.pack.add
local pack_get = vim.pack.get
vim.pack.add = function() end
vim.pack.get = function()
    return {}
end

local pack = require("vellum.plugins.pack")

local names = pack.build_names()
assert(vim.tbl_contains(names, "blink-cmp"), "blink-cmp is missing from the build targets")
assert(vim.fn.exists(":VellumBuild") == 2, "VellumBuild command is missing")
assert(
    vim.tbl_contains(vim.fn.getcompletion("VellumBuild ", "cmdline"), "blink-cmp"),
    "VellumBuild completion is missing blink-cmp"
)

local installed, installed_err = pack.build("blink-cmp")
assert(not installed, "build() accepted a plugin that is not installed")
assert(
    installed_err ~= nil and installed_err:find("is not installed", 1, true) ~= nil,
    "build() returned the wrong error: " .. tostring(installed_err)
)

local unknown, unknown_err = pack.build("not-a-plugin")
assert(not unknown, "build() accepted an unknown plugin")
assert(
    unknown_err ~= nil and unknown_err:find("unknown plugin", 1, true) ~= nil,
    "build() returned the wrong error for an unknown plugin: " .. tostring(unknown_err)
)

-- Blink's build hook removes target/ only after a successful native build.
local completion = require("vellum.lsp.completion")["blink-cmp"]
local previous_blink = package.loaded["blink.cmp"]

local function blink_stub(path, succeeds)
    local available = false
    package.loaded["blink.cmp"] = {
        build = function()
            available = succeeds
            return { pwait = function() end }
        end,
        library_available = function()
            return available
        end,
        get_repo_root = function()
            return path
        end,
    }
end

local function make_target()
    local path = vim.fn.tempname()
    vim.fn.mkdir(vim.fs.joinpath(path, "target"), "p")
    local file = io.open(vim.fs.joinpath(path, "target", "artifact"), "w")
    if file then
        file:write("x")
        file:close()
    end
    return path
end

local successful = make_target()
blink_stub(successful, true)
completion.build()
assert(vim.uv.fs_stat(vim.fs.joinpath(successful, "target")) == nil, "successful build kept target/")
vim.fn.delete(successful, "rf")

local failed = make_target()
blink_stub(failed, false)
completion.build()
assert(vim.uv.fs_stat(vim.fs.joinpath(failed, "target")) ~= nil, "failed build removed target/")
vim.fn.delete(failed, "rf")

package.loaded["blink.cmp"] = previous_blink

vim.pack.add = pack_add
vim.pack.get = pack_get

print("vellum build ok")
vim.cmd("qa!")
