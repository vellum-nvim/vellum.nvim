# Changelog

All notable changes to Vellum are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html) once it reaches `1.0.0`.

## [Unreleased]

## [0.3.0] - 2026-12-28

### Changed

- Vellum now targets Neovim 0.13.0 or newer. Terminal splits use `nvim_win_resize()`, buffer-local mappings and autocommands use the `buf` key, the TypeScript extra uses `Client:stop()`, and lockfile reporting honors `'packlockfile'`.

### Fixed

- Starting with `treesitter_parsers = {}` or no available parsers no longer fails when creating the treesitter `FileType` autocommand.
- A lazy key mapping pressed in a buffer without a filetype still re-dispatches the wildcard `FileType` autocommands.

## [0.2.0] - 2026-12-08

### Added

- The built-in `lsp` extra enables the common LSP plugin stack (Mason, Blink, none-ls, lspsaga, trouble, fidget) without registering a server. Every language extra requires it.
- Extra fields `requires` and `enabled_plugins`: `requires` resolves dependency extras first, and `enabled_plugins` enables existing plugin sections.
- `require("vellum.vscode").setup(opts)`: a first-class VS Code profile that selects the `vscode` preset, installs the VS Code keymaps, clipboard, and notifications, and loads only a minimal core subset. It does not load the standalone UI, shell sync, clipboard option, auto-chdir, theme, extras, LSP, or parsers.
- The `vscode` preset (layer 0: grug-far, hop, autopairs, surround) is part of the core `config.presets`; only the VS Code profile uses it.
- Presets expose positive `plugins` lists and `extends` chains; `config.preset_plugins` records the resolved set and `:VellumConfig` shows it.

### Changed

- The internal module tree was rebuilt around explicit layers: `config/`, `loader/`, `plugins/`, `commands/`, `ui/`, `lsp/`, `core/`, `extras/`, `vscode/`, and `health/`. Modules no longer install plugins or register commands when they are required; `setup()` owns those effects. There are no compatibility shims for the old paths.
- Plugin sections are identified by their section name everywhere; the `vim.pack` repository name is derived inside the loader. `:VellumUpdate`, `:VellumClean`, and `:VellumProfile` resolve the same handle.
- The VS Code profile now registers the read-only observability commands only; terminal, misc, and lifecycle commands are not available there.
- Colorscheme variant ids are stable labels: `everforest-dark` and `everforest-light` replace the emoji ids. `label` is display-only; a cached old id warns and falls back to the configured default.
- The `transparent` highlight patch is isolated in a runtime module with a documented restore path.
- Plugin enablement is one pipeline: preset names, then extra `enabled_plugins` and new sections, then the final `disabled_plugins`. `state.plugins` holds only the effective sections.
- `plugin_overrides` runs only for selected sections, cannot add or enable a plugin, and skips excluded names silently.
- The 16 LSP server registrations moved from `lua/vellum/lsp/lsp.lua` into the matching `lang.*` extras. `state.lsp` comes only from extras and user overrides; a language extra enables the shared LSP stack and its own server.
- `lang.flutter`, `lang.rust`, and `lang.typst` enable flutter-tools, rustaceanvim, and typst-preview through `enabled_plugins`.
- VS Code support is a separate profile now. The core `setup()` no longer branches on `vim.g.vscode`, and extras stay host-agnostic.
- `:VellumInfo` and `:VellumConfig` report the effective plugin set in `--noplugin` sessions too.

### Removed

- `config.presets.*.disabled_plugins` and the preset-to-`disabled_plugins` merge.
- `plugin_filter`, `config.plugin_filters`, and the pack loader filter loop.
- `lua/vellum/lsp/lsp.lua`; custom servers now need `setup.cmd` and `setup.filetypes`.
- The `vscode` extra and the extra fields `presets` and `apply`.
- The `enabled` plugin-section field, the `disabled_features` setup option, and dependency-level `enabled` handling. The VS Code profile composes a minimal core instead of loading the full setup and switching parts off.
- The `<leader>uu` undotree mapping. Vellum never bundled the plugin, so the mapping could not work; define it in your own keymaps with your own plugin section.
- The old internal module paths listed in `docs/compatibility.md`; no compatibility shims are kept.

### Fixed

- A dependency is marked loaded only after its `packadd` succeeds.
- `:VellumUpdate` and `:VellumClean` now pass `vim.pack` repository names, so plugins whose section name differs from their repository name (`mason` → `mason.nvim`) are updated and removed correctly.
- `:VellumUpdate mason`, `:VellumUpdate parsers`, and the automatic post-update sync now run; they previously looked up section names in a pack-name table and reported the plugins as not registered.
- Mason no longer waits for `VellumAfter blink-cmp`, and its Blink capabilities are optional, so disabling Blink no longer stops LSP setup.
- Indent-blankline no longer waits for the treesitter event, so disabling treesitter no longer silently disables it.

## [0.1.1] - 2026-12-07

### Changed

- render-markdown no longer renders LaTeX math, so Markdown buffers stay responsive when `utftex` and `latex2text` are not installed.

### Fixed

- `:VellumProfile` now opens immediately: it reads pack paths directly, caches last-update ages, and scans only changed repositories in the background instead of calling `vim.pack.get()` and one `git log` per plugin on every open.

## [0.1.0] - 2026-12-04

### Added

- Initial release: `require("vellum").setup(opts)` with editor defaults, a `vim.pack` plugin loader with lazy triggers, the default plugin set, 16 preconfigured LSP server entries, 12 built-in language extras, and eight colorscheme families with 21 variants.
- The `:VellumInfo`, `:VellumConfig`, `:VellumLsp`, `:VellumExtras`, `:VellumHealth`, `:VellumCheck`, `:VellumProfile`, `:VellumUpdate`, `:VellumClean`, `:VellumColorscheme`, `:VellumTerm`, `:VellumTokei`, `:VellumView`, `:VellumYank`, `:VellumRepeat`, and `:VellumAbout` commands, plus `:checkhealth vellum` and `:LspInfo`.
- `:VellumBuild [name ...]` runs a plugin's build step on demand, including Blink's native fuzzy matcher (`:VellumBuild blink-cmp`).

### Changed

- Blink now selects its Lua fuzzy matcher when the native library is missing instead of showing Blink V2's lazy.nvim build warning.
- Blink's build step removes the Rust `target/` directory after a successful build; a failed build keeps it for debugging.
- Build failures are reported as warnings instead of aborting the `PackChanged` handler.
- `:checkhealth vellum` reports whether Blink's native fuzzy matcher is built.
- `:VellumUpdate` notifies you when the vim.pack report opens: `:write` applies it and `:quit` cancels.

### Fixed

- `ruff_format` now resolves to the `ruff` Mason package instead of producing a registry lookup error.
- Floating windows now center on the whole editor instead of the current window and account for the border; terminal floats reuse the same helper.

[0.3.0]: https://github.com/vellum-nvim/vellum.nvim/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/vellum-nvim/vellum.nvim/compare/v0.1.1...v0.2.0
[0.1.1]: https://github.com/vellum-nvim/vellum.nvim/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/vellum-nvim/vellum.nvim/releases/tag/v0.1.0
