# AGENTS.md

## Project

vellum.nvim is a Neovim distribution core built on `vim.pack` and based on [IceNvim](https://github.com/Shaobin-Jiang/IceNvim). It packages editor defaults, a small plugin loader, the default plugin set, LSP wiring, built-in extras, and eight colorschemes.

Vellum is a library, not a complete configuration: `require("vellum").setup(opts)` is the only entry point, and the consuming configuration owns `init.lua`. A separate `starter` repository provides a ready-to-use configuration.

## Documentation

Tier: 2 — `README.md`, `LICENSE`, `CHANGELOG.md`, `CONTRIBUTING.md`, `docs/README.md`, `docs/architecture.md`, `docs/migration.md`, `docs/compatibility.md`, `doc/vellum.txt` (+ generated `doc/tags`).

- `README.md` owns the landing page: what/why, requirements, installation, first run, the included set, and the docs map.
- `doc/vellum.txt` is the canonical reference for options, presets, extras, overrides, LSP, commands, updates, and troubleshooting. Keep 78 columns and the help format; regenerate `doc/tags` when tags change.
- `docs/README.md` is the only docs index; every page under `docs/` is reachable from it, and `README.md` links the index.
- `docs/architecture.md` owns module layers, `setup()` order, the plugin loader, LSP and extras pipelines, state, and tests for contributors.
- `docs/migration.md` owns framework migration; `docs/compatibility.md` owns versioning, platform support, the public API, and pinning.
- `CONTRIBUTING.md` owns contributor setup, checks, style, commits, and adding an extra.

User-visible changes update `README.md` and `doc/vellum.txt`, add an `Unreleased` entry to `CHANGELOG.md`, and regenerate `doc/tags`. Public documentation is English; Chinese is reserved for the git-ignored `temp/` scratch, which is never linked from public docs.

User-facing docs contain no repository status, CI details, roadmap, session notes, implementation history, or migration origin; the only origin statement is "based on IceNvim" in `README.md`.

Additions: none.
Omitted: `docs/reference/` (the help file is the reference), `docs/adr/` (no decision log is kept), tutorials and a docs site (no content yet), `SECURITY.md` (no disclosure channel yet).

## Verification

`stylua --check lua tests` and `bash tests/run.sh`; see `CONTRIBUTING.md` for single-test commands and the test layout.

## Known gaps

- `lazy = true` colorschemes are still installed with the rest of the plugin set; only loading is lazy.
- `:VellumUpdate mason` cannot configure a server that was enabled by editing the config without restarting Neovim; the normal first-load path does enable installs in the same session.
- The lazy-trigger machinery (event/ft/keys/cmd), `:VellumUpdate`/`:VellumClean`, `:VellumProfile`, and `:VellumCheck` still have limited coverage; the runtime test covers float centering, setup retry, `:VellumRepeat`, `utils.system`, dependency counts, and the config snapshot.

## Pending decisions

- Whether the starter becomes a GitHub template repository.
- Whether `startup_dir` should default to `nil`.
- Which personal commands should move out of core.
- Whether the core default preset should move to `balanced` once lazy parser installation exists.
