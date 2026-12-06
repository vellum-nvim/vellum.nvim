# Changelog

All notable changes to Vellum are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html) once it reaches `1.0.0`.

## [Unreleased]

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

[0.1.1]: https://github.com/vellum-nvim/vellum.nvim/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/vellum-nvim/vellum.nvim/releases/tag/v0.1.0
