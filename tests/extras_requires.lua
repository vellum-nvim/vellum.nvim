local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)
vim.opt.rtp:prepend(vim.fs.joinpath(root, "tests", "fixtures"))

local extras = require("vellum.extras")

local resolved = extras.resolve({ "lang.requires_a" })
assert(#resolved.names == 2, "requires was not expanded")
assert(resolved.names[1] == "lang.demo", "the dependency should resolve first")
assert(resolved.names[2] == "lang.requires_a", "the dependent extra is missing")
assert(vim.tbl_contains(resolved.parsers, "zig"), "the dependency parser is missing")
assert(vim.tbl_contains(resolved.parsers, "alpha"), "the dependent parser is missing")
assert(resolved.plugins.demo ~= nil, "the dependency plugin section is missing")

local deduped = extras.resolve({ "lang.demo", "lang.requires_a", "lang.demo" })
assert(#deduped.names == 2, "extras were resolved more than once")

local lsp = extras.resolve({ "lang.python" })
assert(#lsp.names == 2, "lang.python did not expand exactly one dependency")
assert(lsp.names[1] == "lsp" and lsp.names[2] == "lang.python", "the lsp extra did not resolve first")
assert(vim.tbl_contains(lsp.enabled_plugins, "mason"), "the lsp extra did not contribute mason")
assert(vim.tbl_contains(lsp.enabled_plugins, "blink-cmp"), "the lsp extra did not contribute blink-cmp")

local cycle_ok, cycle_err = pcall(extras.resolve, { "lang.cycle_a" })
assert(not cycle_ok, "an extra requires cycle resolved")
assert(tostring(cycle_err):find("cycle", 1, true) ~= nil, "the cycle error is unclear: " .. tostring(cycle_err))

local missing = extras.resolve({ "lang.requires_missing" })
assert(#missing.names == 1 and missing.names[1] == "lang.requires_missing", "a missing dependency broke the extra")
assert(vim.tbl_contains(missing.parsers, "beta"), "the extra after a missing dependency was not merged")

print("vellum extras requires ok")
vim.cmd("qa!")
