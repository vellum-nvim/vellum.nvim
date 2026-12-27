# vellum.nvim

A Neovim distribution core built on `vim.pack`. It packages editor defaults, a small plugin loader, the default plugin set, LSP wiring, built-in extras, and eight colorscheme families; personal workflows stay in the consuming configuration.

Configure it from your own `init.lua` with `require("vellum").setup(opts)`, or start from the [starter](https://github.com/vellum-nvim/starter), a ready-to-use configuration built on it.

## Features

- **vim.pack-native:** no lazy.nvim compatibility layer, no second package manager, and no hidden loader state.
- **No globals:** modules are explicit; `require("vellum")` and `require("vellum.vscode")` are the only entry points.
- **Auditable:** `:VellumConfig`, `:VellumInfo`, `:VellumLsp`, and `:VellumExtras` show the merged state instead of hiding it.
- **Built-in extras:** language packs and the shared LSP stack ship with Vellum, so `extras = { "lang.python" }` needs no extra installation.
- **Small surface:** the core keeps the defaults and the loader; the starter stays a template.

## Requirements

Neovim `0.13.0` or newer and Git. The build tools are only needed for specific plugins; [Installation](docs/installation.md#requirements) lists them and what `:checkhealth vellum` reports.

## Installation

### Starter

The starter is the shortest path to a working editor:

```sh
git clone https://github.com/vellum-nvim/starter.git ~/.config/nvim
```

Start Neovim, accept the `vim.pack` install prompt, and restart once.

### Manual

Add Vellum to the runtime path and call `setup()` from `init.lua`:

```lua
vim.pack.add({
    {
        src = "https://github.com/vellum-nvim/vellum.nvim",
        version = vim.version.range("0.3"),
    },
})

require("vellum").setup()
```

[Installation](docs/installation.md) covers Windows, local checkouts, build tools, the first run, and verification.

## What is included

13 built-in extras (12 language packs plus `lsp`), 16 LSP server registrations, and eight colorscheme families with 21 light and dark variants. [Plugins and extras](docs/plugins.md) lists the plugin set and the colorschemes.

## Documentation

- [Documentation index](docs/README.md): installation, configuration, the included set, updating, migration, architecture, and compatibility.
- `:help vellum` after installing, or [doc/vellum.txt](doc/vellum.txt): the reference for options, presets, extras, overrides, LSP, commands, updates, and troubleshooting.
- [CHANGELOG.md](CHANGELOG.md): release notes.
- [CONTRIBUTING.md](CONTRIBUTING.md): development setup, checks, and the extra workflow.

## Compatibility

Vellum targets Neovim `0.13.0` or newer on Linux, macOS, and Windows. Versioning, deprecation, pinning, and the public-API policy live in [docs/compatibility.md](docs/compatibility.md).

## License

[MIT](LICENSE) © ChenXu Huang. Based on [IceNvim](https://github.com/Shaobin-Jiang/IceNvim).
