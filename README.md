# vellum.nvim

A Neovim distribution core built on `vim.pack` and based on [IceNvim](https://github.com/Shaobin-Jiang/IceNvim). It packages editor defaults, a small plugin loader, the default plugin set, LSP wiring, built-in extras, and eight colorscheme families; personal workflows stay in the consuming configuration.

**Vellum is a library, not a complete config:** it never calls `setup()` on its own. The [starter](https://github.com/vellum-nvim/starter) is a ready-to-use template built on it.

## Why Vellum

- **vim.pack-native:** no lazy.nvim compatibility layer, no second package manager, and no hidden loader state.
- **No globals:** modules are explicit; `require("vellum")` and `require("vellum.vscode")` are the only entry points.
- **Auditable:** `:VellumConfig`, `:VellumInfo`, `:VellumLsp`, and `:VellumExtras` show the merged state instead of hiding it.
- **Built-in extras:** language packs and the shared LSP stack ship with Vellum, so `extras = { "lang.python" }` needs no extra installation. The VS Code profile is built in as well.
- **Small surface:** the starter stays a template; the core stays a library.

## Requirements

- Neovim `0.12.0` or newer. Vellum uses `vim.pack`, `vim.lsp.config` auto-discovery, and the `main` branch of nvim-treesitter.
- Git, because `vim.pack` clones plugins into `stdpath("data")` on first start.
- Recommended build tools: a C compiler and `cmake` (telescope-fzf-native), `cargo` (blink.cmp's native fuzzy matcher; Blink uses its Lua matcher without it), `node` and `npm` (most Mason packages), the `tree-sitter` CLI, `python3`, and `gzip` or `7z`.
- Optional feature tools: `rg` and `fd` for Telescope pickers, `lazygit` for `<leader>gg`, `tokei` for `:VellumTokei`, and a Nerd Font.

`:checkhealth vellum` reports missing required tools as errors and missing optional or platform-specific tools (including `curl`, `wget`, `fd`, `rg`, `yarn`, `pip3`, `cl` on Windows, and `unzip`, `xclip`, and `zip` on Linux) as warnings with a hint. It also reports whether Blink's native fuzzy matcher is built.

## Installation

### Starter

The starter is the shortest path to a working editor. Back up an existing configuration and clone the template repository into place:

```sh
mv ~/.config/nvim ~/.config/nvim.bak
git clone https://github.com/vellum-nvim/starter.git ~/.config/nvim
```

On Windows with PowerShell:

```powershell
Move-Item $HOME\AppData\Local\nvim $HOME\AppData\Local\nvim.bak
git clone https://github.com/vellum-nvim/starter.git $HOME\AppData\Local\nvim
```

The starter is a template: after cloning, create your own repository from it or remove its `.git` directory before making it your config.

### Manual

Add Vellum to the runtime path and call `setup()` from your `init.lua`:

```lua
vim.pack.add({
    {
        src = "https://github.com/vellum-nvim/vellum.nvim",
        version = vim.version.range("0.2"),
    },
})

require("vellum").setup()
```

To use a local checkout instead of the released version, skip `vim.pack.add` and prepend it to the runtime path:

```lua
vim.opt.rtp:prepend(vim.fn.expand("~/Projects/vellum.nvim"))

require("vellum").setup()
```

Vellum manages its plugins with the same `vim.pack` instance as the consuming configuration, so every plugin appears in `:VellumProfile`.

## First run

Start Neovim and accept the `vim.pack` install prompt. Wait for the plugin downloads, then restart once.

Blink builds its native fuzzy matcher on install when `cargo` is available. Without Rust, Vellum selects Blink's Lua matcher; install Rust and run `:VellumBuild blink-cmp` to rebuild. A successful build removes the Rust `target/` directory; a failed build keeps it for debugging.

No LSP server is registered by default. A language extra treats the `lsp` extra as a dependency, so `extras = { "lang.python" }` enables the common LSP plugin stack, registers pyright, and appends the Python parser in one step. Mason installs enabled servers on the first start and Vellum enables them as soon as the install finishes; no extra restart is needed. A custom server needs `extras = { "lsp" }`, `setup.cmd`, and `setup.filetypes`.

## Configure

Pass extras to `setup()`. The `:help vellum` reference covers every option, preset, merge rule, and command.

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

A language extra registers its server, enables its plugin (when it has one), and appends its parsers; it also pulls in the `lsp` extra, which enables Mason, blink.cmp, none-ls, lspsaga, trouble, and fidget. Same-named `plugins` sections keep the default fields and deep-merge `opts`; set `replace = true` to replace a section whole, or `opts = false` to clear its default opts. A new `plugins` section is enabled automatically. The snippet example above applies when you add LuaSnip yourself: Blink uses the `default` snippet preset out of the box.

To use a known but disabled server, enable the matching language extra and turn the registration on with `lsp`:

```lua
require("vellum").setup({
    extras = { "lang.lua" },
    lsp = { emmylua_ls = { enabled = true } },
})
```

`emmylua_ls` lives in `lang.lua`; `json-lsp` lives in `lang.web`. Neither registration exists unless that language extra is enabled.

### VS Code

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

## What is included

Vellum ships 13 built-in extras (12 language packs plus `lsp`) and 16 LSP server registrations carried by the language extras. No server is registered until a language extra is enabled.

- Editing: autopairs, better-escape, surround, indent-blankline, nvim-tree, telescope, hop, todo-comments, grug-far.
- LSP: the `lsp` extra enables mason, mason-lspconfig, nvim-lspconfig, none-ls (+ extras), blink.cmp, lspsaga, trouble, and fidget.
- Language plugins: flutter-tools, rustaceanvim, and typst-preview are enabled by `lang.flutter`, `lang.rust`, and `lang.typst` respectively.
- Git: gitsigns, neogit.
- UI: lualine, dashboard, which-key, scrollview, colorful-winsep, transparent, colorizer, render-markdown.
- Syntax and folding: nvim-treesitter, nvim-ufo.

LuaSnip is not bundled.

Colorschemes: cyberdream, everforest, gruvbox, kanagawa, monet, nightfox, tokyonight, and vague, with 21 selectable light and dark variants. Run `:VellumColorscheme <name>`; tab completion lists the variants.

## Updating

Run `:VellumUpdate` to fetch plugin updates and open the `vim.pack` report; `:write` applies it and `:quit` cancels. With a bang, updates apply without the report. Mason packages and treesitter parsers are synchronized after the plugin update; `:help vellum-update` covers the lockfile and rollback.

## Documentation

- [Documentation index](docs/README.md): every guide in this repository.
- `:help vellum` after installing, or [doc/vellum.txt](doc/vellum.txt) in the repository: the reference for setup options, presets, extras, overrides, LSP, commands, updates, and troubleshooting.
- [CHANGELOG.md](CHANGELOG.md): release notes.
- [CONTRIBUTING.md](CONTRIBUTING.md): development setup, checks, and the extra workflow.

## Compatibility

Vellum targets Neovim `0.12.0` or newer on Linux, macOS, and Windows.

The versioning, deprecation, pinning, and public-API policy lives in [docs/compatibility.md](docs/compatibility.md); release notes live in [CHANGELOG.md](CHANGELOG.md). Migration guides for LazyVim, NvChad, and AstroNvim live in [docs/migration.md](docs/migration.md).

## License

[MIT](LICENSE) © ChenXu Huang. Based on [IceNvim](https://github.com/Shaobin-Jiang/IceNvim).
