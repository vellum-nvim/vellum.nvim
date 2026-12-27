# Installation

Installing Vellum means adding it to the runtime path and calling `setup()` once from the configuration's `init.lua`. The [starter](https://github.com/vellum-nvim/starter) does that wiring for you; the manual route adds Vellum to an existing configuration.

`:help vellum` is the reference for every option and command. This page covers the requirements and both installation routes.

## Requirements

- Neovim `0.13.0` or newer. Vellum uses `vim.pack`, `vim.lsp.config` auto-discovery, and the `main` branch of nvim-treesitter.
- Git, because `vim.pack` clones plugins into `stdpath("data")` on first start.
- Recommended build tools: a C compiler and `cmake` (telescope-fzf-native), `cargo` (blink.cmp's native fuzzy matcher; Blink uses its Lua matcher without it), `node` and `npm` (most Mason packages), the `tree-sitter` CLI, `python3`, and `gzip` or `7z`.
- Optional feature tools: `rg` and `fd` for Telescope pickers, `lazygit` for `<leader>gg`, `tokei` for `:VellumTokei`, and a Nerd Font.

`:checkhealth vellum` reports missing required tools as errors and missing optional or platform-specific tools (including `curl`, `wget`, `fd`, `rg`, `yarn`, `pip3`, `cl` on Windows, and `unzip`, `xclip`, and `zip` on Linux) as warnings with a hint. It also reports whether Blink's native fuzzy matcher is built.

## Starter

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

## Manual

Add Vellum to the runtime path and call `setup()` from your `init.lua`:

```lua
vim.pack.add({
    {
        src = "https://github.com/vellum-nvim/vellum.nvim",
        version = vim.version.range("0.3"),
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

## Verify

```vim
:VellumInfo
:VellumLsp
:VellumConfig
```

`:VellumInfo` shows the version, paths, plugin counts, and startup time. `:VellumLsp` lists the enabled servers and their formatters. `:VellumConfig` shows the merged configuration.

Next: [configure Vellum](configuration.md), or read [the included set](plugins.md).
