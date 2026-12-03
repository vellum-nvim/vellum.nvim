# vellum.nvim

A Neovim distribution core built on `vim.pack` and based on [IceNvim](https://github.com/Shaobin-Jiang/IceNvim). It packages editor defaults, a small plugin loader, the default plugin set, LSP wiring, built-in extras, and eight colorscheme families; personal workflows stay in the consuming configuration.

**Vellum is a library, not a complete config:** it never calls `setup()` on its own. The [starter](https://github.com/vellum-nvim/starter) is a ready-to-use template built on it.

## Why Vellum

- **vim.pack-native:** no lazy.nvim compatibility layer, no second package manager, and no hidden loader state.
- **No globals:** modules are explicit, and `require("vellum")` is the only entry point.
- **Auditable:** `:VellumConfig`, `:VellumInfo`, `:VellumLsp`, and `:VellumExtras` show the merged state instead of hiding it.
- **Built-in extras:** language packs ship with Vellum, so `extras = { "lang.python" }` needs no extra installation.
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
        version = vim.version.range("0.1"),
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

No LSP server is enabled by default. After you enable servers in `setup()`, Mason installs their packages on the first start and Vellum enables them as soon as the install finishes; no extra restart is needed. A custom server needs `setup.cmd` and `setup.filetypes`.

## Configure

Pass extras and the servers you use to `setup()`. The `:help vellum` reference covers every option, preset, merge rule, and command.

```lua
require("vellum").setup({
    extras = { "lang.python", "lang.rust" },
    lsp = {
        pyright = { enabled = true },
    },
    plugins = {
        ["blink-cmp"] = {
            opts = { snippets = { preset = "luasnip" } },
        },
    },
})
```

An extra enables its LSP entry and parser list. Same-named `plugins` sections keep the default fields and deep-merge `opts`; set `replace = true` to replace a section whole, or `opts = false` to clear its default opts. The snippet example above applies when you add LuaSnip yourself: Blink uses the `default` snippet preset out of the box.

## What is included

Vellum ships 12 built-in extras and 16 preconfigured LSP server entries. None of the LSP servers is enabled by default.

- Editing: autopairs, better-escape, surround, indent-blankline, nvim-tree, telescope, hop, todo-comments, grug-far.
- LSP: mason, mason-lspconfig, nvim-lspconfig, none-ls (+ extras), blink.cmp, lspsaga, trouble, fidget.
- Language plugins: flutter-tools, rustaceanvim, typst-preview (gated by the matching `lsp` entry).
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
