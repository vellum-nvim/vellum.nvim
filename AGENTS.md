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
- User-facing docs contain no repository status, CI details, roadmap, session notes, implementation history, or migration origin; the only origin statement is "based on IceNvim" in `README.md`.
- `temp/` is git-ignored Chinese scratch (`temp/roadmap.md`, `temp/audit-2026-11-30.md`); never link it from public docs.

Additions: none.
Omitted: `docs/reference/` (the help file is the reference), `docs/adr/` (decisions live in this file), tutorials and a docs site (no content yet), `SECURITY.md` (no disclosure channel yet).

## Repository layout

| Path | Contents |
| --- | --- |
| `lua/vellum/init.lua` | `setup()` orchestration and hook order |
| `lua/vellum/config.lua` | defaults, merge semantics, presets, extras intake |
| `lua/vellum/state.lua` | shared runtime state |
| `lua/vellum/core/` | editor behavior independent of plugins |
| `lua/vellum/plugins/` | default plugin table, `vim.pack` loader, lifecycle commands |
| `lua/vellum/lsp/` | LSP server data and LSP-related plugin sections |
| `lua/vellum/extras/` | built-in language extras and the display registry |
| `doc/`, `docs/` | `:help vellum`, docs index, architecture, migration, and compatibility pages |
| `tests/` | self-contained headless tests and `tests/run.sh` |

Dependency direction is one-way: `init` → `config`/`state` → `core` → `plugins` → `lsp`/`extras`. `core` must not require `plugins`; share runtime data through `vellum.state`.

## Conventions

- Read the relevant modules before editing; keep the existing Lua style.
- Lua follows `.editorconfig` and StyLua: 4 spaces, double quotes, 120 columns.
- Do not add globals; modules are explicit.
- User-visible changes update `README.md` and `doc/vellum.txt`, add an `Unreleased` entry to `CHANGELOG.md`, and regenerate `doc/tags`.
- Public documentation is English; Chinese is reserved for `temp/` notes.

## Current state (2026-12-01)

- Version `0.1.0` in `lua/vellum/version.lua`; branch `main`; the repository was reinitialized with a single initial commit; no tag exists yet.
- The P1/P2 work and the audit fixes are committed in that initial commit.
- `CHANGELOG.md` is an empty Keep a Changelog template until the first release entry is added.
- The starter is a sibling checkout (`../vellum-starter`) with its own repository, smoke test, and CI. It uses the `balanced` preset.
- `temp/audit-2026-11-30.md` records the original findings; the fixed items are listed in this file and `CHANGELOG.md` history was intentionally reset.

## Development history

### P0 — installable core

- Added `lua/vellum/version.lua`, `CHANGELOG.md`, `.stylua.toml`, and the compatibility policy.
- Moved the starter to its own repository with `VELLUM_SOURCE` support for local development.
- Added aggregated `:checkhealth vellum`, `:VellumInfo`, and `:VellumCheck`.
- Added `:VellumUpdate` (`all`, `plugins`, `mason`, `parsers`, `sync`, plus `!`) and `:VellumClean`.
- Plugin load failures are recorded in `state.profile.errors` instead of aborting startup.
- Added CI for three platforms on Neovim 0.12.6, StyLua, the smoke tests, and help tags; the starter has its own CI and tag release.
- Added `doc/vellum.txt` and `doc/tags`.

### P1 — configuration ergonomics

- Same-named plugin sections now deep-merge; `opts` may be a function and supports `replace = true` and `opts = false`.
- Added `:VellumConfig` and `:VellumLsp`; unknown disabled, override, and LSP names warn.
- `setup()` only sets the leader when it is unset.
- Added `preset = "full" | "balanced" | "minimal"`; an explicit parser list wins.
- Added 12 built-in language extras; there is no separate extras repository.

### P2 — ecosystem and docs

- Added `CONTRIBUTING.md`, `docs/migration.md`, `docs/compatibility.md`, and the issue/PR templates.
- Rewrote the README around installation and usage.

### Decisions

- `vim.pack` only; no lazy.nvim compatibility layer.
- Two repositories: this library and the starter template.
- Extras ship in core.
- Public docs are English; `temp/` notes may be Chinese.
- The core default preset stays `full` for compatibility; the starter opts into `balanced`.

## Verification

Run from the repository root with Neovim 0.12.6 or newer:

```sh
stylua --check lua tests
bash tests/run.sh
```

- `tests/run.sh` discovers every `tests/*.lua`, runs each in a fresh Neovim process with `-u NONE`, and uses `-c "cq"` so a failed assertion fails the shell. Each test is self-contained: it prepends the repository to `runtimepath`, calls `setup()`, asserts, and calls `qa!` on success. `tests/health.lua` checks the `:checkhealth vellum` report for `ERROR`.
- A single test can be run directly with `nvim --headless --noplugin -u NONE -c "luafile tests/<name>.lua" -c "cq"`.
- For the starter, set `VELLUM_SOURCE` to this checkout (`$env:VELLUM_SOURCE` in PowerShell) and run its own smoke test from the starter repository.
- Full plugin load check, using an installed consumer config: `nvim --headless -u <consumer-init> -c "lua local r = require('vellum.plugins.check').run(); print(#r.passed, #r.failed, #r.skipped)" -c "qa!"`.

## Known gaps

- `lazy = true` colorschemes are still installed with the rest of the plugin set; only loading is lazy.
- `:VellumUpdate mason` cannot configure a server that was enabled by editing the config without restarting Neovim; the normal first-load path does enable installs in the same session.
- The lazy-trigger machinery (event/ft/keys/cmd), `:VellumUpdate`/`:VellumClean`, `:VellumProfile`, and `:VellumCheck` still have limited coverage; the runtime test covers setup retry, `:VellumRepeat`, `utils.system`, dependency counts, and the config snapshot.
- No release tag exists yet; the changelog is intentionally empty until the first release entry is added.

## Pending decisions

- Whether the starter becomes a GitHub template repository.
- Whether `startup_dir` should default to `nil`.
- Which personal commands should move out of core.
- Whether the core default preset should move to `balanced` once lazy parser installation exists.
- Create the `v0.1.0` tag when the first release entry is added to `CHANGELOG.md`.
