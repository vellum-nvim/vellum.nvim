# Configuration

Call `require("vellum").setup(opts)` from `init.lua`. Options are merged over the defaults, so a configuration only sets what it changes. `:help vellum` is the reference for every option, preset, merge rule, and command; this page covers the patterns most configurations need.

## Presets

`preset` selects the base plugin set: `minimal`, `balanced`, or `full`. The `vscode` preset exists for the VS Code profile, which selects it on its own. `:help vellum-presets` lists what each includes, and `:VellumConfig` shows the resolved set.

## Extras

Pass extras to `setup()`:

```lua
require("vellum").setup({
    extras = { "lang.python", "lang.rust" },
    plugins = {
        ["blink-cmp"] = {
            opts = { snippets = { preset = "luasnip" } },
        },
    },
})
```

A language extra registers its server, enables its plugin (when it has one), and appends its parsers; it also pulls in the `lsp` extra, which enables Mason, blink.cmp, none-ls, lspsaga, trouble, and fidget. `:VellumExtras` lists the built-in extras and which ones are enabled.

The example above applies when you add LuaSnip yourself: Blink uses the `default` snippet preset out of the box.

## Plugin overrides

Same-named `plugins` sections keep the default fields and deep-merge `opts`; set `replace = true` to replace a section whole, or `opts = false` to clear its default opts. A new `plugins` section is enabled automatically.

## LSP

To use a known but disabled server, enable the matching language extra and turn the registration on with `lsp`:

```lua
require("vellum").setup({
    extras = { "lang.lua" },
    lsp = { emmylua_ls = { enabled = true } },
})
```

`emmylua_ls` lives in `lang.lua`; `json-lsp` lives in `lang.web`. Neither registration exists unless that language extra is enabled. A custom server needs `extras = { "lsp" }`, `setup.cmd`, and `setup.filetypes`; `:help vellum-lsp` covers the registration fields.

## VS Code

Inside [vscode-neovim](https://github.com/vscode-neovim/vscode-neovim), use the dedicated profile instead of the full Neovim setup:

```lua
if vim.g.vscode ~= nil then
    require("vellum.vscode").setup({
        plugins = {
            luasnip = require("plugins.luasnip"),
        },
        keymaps = require("config.keymaps"),
    })
else
    require("vellum").setup({
        preset = "balanced",
        extras = { "lang.lua", "lang.python" },
    })
end
```

`vellum.vscode.setup()` selects the `vscode` preset (grug-far, hop, autopairs, surround), maps LSP, git, terminal, file, and theme actions to VS Code, installs the extension clipboard and notifications, and loads only the core subset the editor needs. It registers the read-only observability commands (`:VellumInfo`, `:VellumConfig`, `:VellumLsp`, `:VellumExtras`, `:VellumAbout`, and `:VellumHealth`) but not the updater, profile, terminal, or misc commands. It does not load the standalone UI, shell sync, clipboard option, auto-chdir, theme, extras, LSP, or treesitter parsers, so those configuration blocks stay in the Neovim branch. The core `setup()` never checks `vim.g.vscode`; the split is explicit at the entrypoint.

Next: [plugins and extras](plugins.md), or [updating](updating.md).
