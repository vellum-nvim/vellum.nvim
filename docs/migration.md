# Migrating to Vellum

Vellum is not a lazy.nvim compatibility layer. Migration is manual: keep your options, keymaps, and personal plugins, and translate the loader-specific parts. This guide maps the common pieces from LazyVim, NvChad, and AstroNvim.

## Before you start

1. Back up `~/.config/nvim`.
2. Install Neovim `0.12.0` or newer and make sure `git` works.
3. Start from the [starter](https://github.com/vellum-nvim/starter) or follow [Installation](../README.md#installation) to add Vellum manually. Enable the first language through `extras`, for example `extras = { "lang.lua" }`.
4. Run `:VellumInfo`, `:VellumConfig`, and `:checkhealth vellum` before adding personal plugins.

## LazyVim

| LazyVim | Vellum |
| --- | --- |
| `lua/plugins/*.lua` specs | `plugins` table passed to `setup()` |
| `opts = function(_, opts)` | `opts = function(defaults, config)` |
| `LazyVim/LazyVim` extras | built-in `extras = { "lang.python" }` |
| `:LazyExtras` | `:VellumExtras` |
| `:Lazy update` | `:VellumUpdate` |
| `:LazyHealth` | `:VellumCheck` and `:checkhealth vellum` |
| `lazy-lock.json` | `nvim-pack-lock.json` |
| `lazy.nvim` spec keys such as `keys`, `event`, `cmd` | same names on a Vellum section |

A LazyVim plugin spec translates directly when it is already data:

```lua
-- LazyVim
{
    "folke/todo-comments.nvim",
    event = "VeryLazy",
    opts = {},
}

-- Vellum
require("vellum").setup({
    plugins = {
        ["todo-comments"] = {
            "folke/todo-comments.nvim",
            event = "VeryLazy",
            opts = {},
        },
    },
})
```

For a default section, only write the fields you change. Vellum deep-merges `opts`:

```lua
require("vellum").setup({
    plugins = {
        ["blink-cmp"] = {
            opts = { snippets = { preset = "luasnip" } },
        },
    },
})
```

LazyVim's `opts = function(_, opts)` becomes:

```lua
opts = function(defaults, config)
    defaults.snippets.preset = "luasnip"
    return defaults
end
```

There is no `LazyVim` plugin to keep; do not install LazyVim alongside Vellum.

## NvChad

- NvChad's starter is replaced by the [Vellum starter](https://github.com/vellum-nvim/starter); do not clone NvChad's config.
- NvChad's UI layer (base46, tabufline, nvchad/ui) is intentionally not bundled. Keep your colorscheme and statusline choices in personal sections if you need them.
- `lua/plugins/init.lua` tables become the `plugins` option. Same-name sections merge with Vellum defaults instead of replacing them.
- `lua/config/keymaps.lua` and `lua/config/options.lua` can usually be copied with little change; pass keymaps through `keymaps = require("config.keymaps")`.
- NvChad language setup becomes `extras = { "lang.python", "lang.rust" }`; a server without a built-in extra needs `extras = { "lsp" }` and its own `lsp` entry.

## AstroNvim

| AstroNvim | Vellum |
| --- | --- |
| `AstroNvim/template` | `vellum-nvim/starter` |
| `AstroCommunity` language packs | built-in `extras` |
| `:AstroUpdate` | `:VellumUpdate` |
| `:AstroVersion` | `:VellumInfo` |
| `:AstroReload` | restart Neovim after editing the config |
| `lazy.nvim` specs | `plugins` sections |

AstroCommunity plugins that are not in Vellum's default set can be copied as ordinary Vellum sections. Do not install AstroNvim itself.

## LSP, formatters, and parsers

- Use `extras = { "lang.python" }` for the common case; `:VellumExtras` lists every built-in name.
- Mason installs a Mason-managed server on the first start. Vellum configures the server before the install and enables it when the install finishes, so no restart is needed.
- Use the `lsp` table to override a registration carried by an enabled language extra, or to add a custom server (with `extras = { "lsp" }`, `setup.cmd`, and `setup.filetypes`):

```lua
require("vellum").setup({
    extras = { "lang.python" },
    lsp = {
        pyright = {
            setup = {
                settings = { python = { analysis = { typeCheckingMode = "strict" } } },
            },
        },
    },
})
```

- An extra's parser list is appended to the active preset, unless you pass an explicit `treesitter_parsers` list, which wins.
- Formatters come from an enabled LSP entry's `formatter` field and run through none-ls. Disabled entries do not register formatter sources.

## Keymaps and options

- Copy personal options into `lua/config/options.lua` or set them before `setup()`.
- A pre-set `vim.g.mapleader` or `vim.g.maplocalleader` wins over the `leader`/`localleader` options.
- Personal keymaps go in `lua/config/keymaps.lua` and are passed as `keymaps = require("config.keymaps")`.
- A core mapping can be removed by setting its name to `false` in the `keymaps` table.

## What is intentionally not supported

- A lazy.nvim compatibility layer or `lazy.nvim` spec loader.
- Automatic `setup()`; the consuming config owns the entry point.
- A `Vellum` global.
- NvChad/AstroNvim UI parity; use personal plugin sections for additional UI.
- A separate extras repository; extras ship with Vellum.
