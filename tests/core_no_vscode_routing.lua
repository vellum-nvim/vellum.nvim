vim.g.vscode = true

local source = debug.getinfo(1, "S").source:sub(2)
local root = vim.fs.dirname(vim.fs.dirname(source))
vim.opt.rtp:prepend(root)

require("vellum").setup({ plugins = false })

local config = require("vellum.config")
local state = require("vellum.state")

assert(config.preset == "full", "core setup routed to the vscode preset")
assert(#config.preset_plugins == 29, "core setup did not use the default preset")
assert(config.disabled_features == nil, "core setup used feature switches without a profile")
assert(vim.o.number == true, "core setup skipped the standalone UI")
assert(vim.o.relativenumber == true, "core setup skipped the standalone UI")
assert(state.keymap.format_buffer == nil, "core setup installed a VS Code keymap")
assert(next(state.lsp) == nil, "core setup registered an LSP server")

print("vellum core ignores vscode ok")
vim.cmd("qa!")
