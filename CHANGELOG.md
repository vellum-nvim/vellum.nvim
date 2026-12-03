# Changelog

All notable changes to Vellum are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html) once it reaches `1.0.0`.

## [Unreleased]

### Added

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
