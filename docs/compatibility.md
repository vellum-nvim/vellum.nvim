# Compatibility and deprecation policy

Vellum targets Neovim's `vim.pack` workflow and is supported on Linux, macOS, and Windows.

## Compatibility matrix

| Vellum | Neovim | vim.pack | Platforms |
| --- | --- | --- | --- |
| `0.1.x` | `0.12.0` or newer | required | Linux, macOS, Windows with Neovim `0.12.6` |
| later `0.x` | latest stable Neovim at release time | required | same platforms |

- `vim.pack` is still experimental in Neovim. A Neovim release that changes it may require a Vellum minor release even if Vellum's own API is unchanged.
- The minimum Neovim version is declared in `lua/vellum/version.lua` and checked by `:checkhealth vellum`.
- The starter and extras work the same on all three platforms.

## Breaking changes

- Vellum follows Semantic Versioning after `1.0.0`.
- While the version stays in `0.x`, a minor release may contain a documented breaking change. Every one is listed under `Changed` in `CHANGELOG.md` with a migration note.
- Patch releases do not intentionally break the public API: `setup()` options, command names, `extras` names, and the plugin section schema.
- Deprecations are announced in `CHANGELOG.md` at least one minor release before removal, when practical.

## Public API

The supported surface is:

- `require("vellum").setup(opts)` and the options documented in `:help vellum`.
- The commands listed in `:help vellum-commands`.
- The plugin section schema and `opts` function signature.
- The `extras = { "..." }` names listed by `:VellumExtras`.

Internals under `lua/vellum/plugins/`, `lua/vellum/core/`, and `lua/vellum/extras/lang/` are not a stable API unless documented here.

## Pinning

- Pin Vellum with `vim.pack.add({ ..., version = vim.version.range("0.1") })` or an exact tag/commit.
- Commit `nvim-pack-lock.json` for reproducible plugin revisions.
- For the update and rollback procedure, see the "Updates and rollback" section of [doc/vellum.txt](../doc/vellum.txt).
