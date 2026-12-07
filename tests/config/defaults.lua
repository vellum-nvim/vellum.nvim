local support = dofile("tests/support/init.lua")
support.prepend_rtp()

local config = require("vellum.config")

support.eq(require("vellum.config"), config, "the config module must be a singleton")
support.eq(package.loaded["vellum.extras"], nil, "config pulled in the extras resolver at require time")
support.eq(config.preset, "full", "default preset")
support.eq(config.leader, " ", "default leader")
support.eq(config.localleader, ",", "default localleader")
support.eq(config.colorscheme, "tokyonight", "default colorscheme")
support.eq(config.startup_dir, "~", "default startup_dir")
support.eq(config.max_file_size, 1024 * 1024, "default max_file_size")
support.eq(config.auto_chdir, true, "default auto_chdir")
support.eq(#config.treesitter_parsers, 26, "default parser count")
support.eq(config.mason_aliases.ruff_format, "ruff", "ruff_format alias")
support.eq(config.mason_aliases.tex_fmt, "tex-fmt", "tex_fmt alias")
support.eq(config.groups.l, "+lsp", "which-key lsp group")
support.eq(config.chdir_root_pattern[1], ".git", "default chdir markers")
support.eq(#config.plugins, 0, "user plugins start empty")
support.eq(#config.extras, 0, "extras start empty")
support.eq(#config.lsp, 0, "LSP registrations start empty")
support.eq(#config.keymaps, 0, "keymaps start empty")

for _, name in ipairs({ "minimal", "balanced", "full", "vscode" }) do
    support.truthy(type(config.presets[name]) == "table", "missing preset " .. name)
end
support.eq(config.presets.full.extends, "balanced", "full extends balanced")
support.falsy(config.presets.full.treesitter_parsers, "full inherits the default parser list")

support.finish("config/defaults")
