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
- vscode-neovim support is the separate `require("vellum.vscode").setup(opts)` profile. It selects the `vscode` preset, installs the VS Code keymaps, clipboard, and notifications, and loads only the core subset it needs; it never loads extras, LSP, parsers, the standalone UI, shell sync, the clipboard option, auto-chdir, or the theme. The core `setup()` does not branch on `vim.g.vscode`.
- Presets are positive plugin lists. A plugin excluded by a preset is absent from `state.plugins`; it is not reported as disabled.
- No LSP server is registered by default. A language extra requires the `lsp` extra, enables the common LSP plugin stack, and carries its server registration. `emmylua_ls` and `json-lsp` are available-but-disabled registrations in `lang.lua` and `lang.web`.
- The built-in extras count is 13: 12 language extras and `lsp`.

## Breaking changes

- Vellum follows Semantic Versioning after `1.0.0`.
- While the version stays in `0.x`, a minor release may contain a documented breaking change. Every one is listed under `Changed` in `CHANGELOG.md` with a migration note.
- Patch releases do not intentionally break the public API: `setup()` options, command names, `extras` names, and the plugin section schema.
- Deprecations are announced in `CHANGELOG.md` at least one minor release before removal, when practical.

The enablement refactor is a documented `0.x` breaking change:

- `config.preset.disabled_plugins` is removed; presets list plugins positively. Move a custom preset to a positive `plugins` list or use a higher preset.
- `plugin_filter` and `config.plugin_filters` are removed. Select plugins with a preset or an extra's `enabled_plugins`; VS Code uses the `vellum.vscode` profile and the `vscode` preset instead of filtering.
- The `vscode` extra is removed. Use `require("vellum.vscode").setup(opts)` in the vscode-neovim branch; the core `setup()` no longer adapts to `vim.g.vscode`.
- The extra fields `presets` and `apply` are removed. Extras are data again; host behavior lives in the VS Code profile.
- The `disabled_features` setup option is removed. The VS Code profile composes a minimal core instead of loading the full setup and turning parts off.
- `plugin_overrides` only receives selected sections and cannot add, enable, or disable one.
- `lua/vellum/lsp/lsp.lua` is removed. Known server registrations exist only when their language extra is enabled; a custom server needs `extras = { "lsp" }`, `setup.cmd`, and `setup.filetypes`.
- The `enabled` field on a plugin section is removed. Presets and extra `enabled_plugins` control inclusion; `disabled_plugins` is the only final removal.
- `state.plugins` now holds only the effective sections; code that checked `state.plugins[name].enabled` should test for presence instead.

## Public API

The supported surface is:

- `require("vellum").setup(opts)` and the options documented in `:help vellum`.
- `require("vellum.vscode").setup(opts)` and the profile options documented in `:help vellum-vscode`.
- The preset names `full`, `balanced`, `minimal`, and `vscode`.
- The commands listed in `:help vellum-commands`.
- The plugin section schema and `opts` function signature.
- The `extras = { "..." }` names listed by `:VellumExtras`, and the extra fields documented in `:help vellum-extras` (`plugins`, `enabled_plugins`, `requires`, `lsp`, `parsers`, `keymaps`, `groups`, `disabled_plugins`).

Internals under `lua/vellum/plugins/`, `lua/vellum/core/`, and `lua/vellum/extras/lang/` are not a stable API unless documented here. The same applies to the internals of `lua/vellum/vscode/`; its public surface is the `setup()` options and the behavior described in `:help vellum-vscode`.

## Pinning

- Pin Vellum with `vim.pack.add({ ..., version = vim.version.range("0.1") })` or an exact tag/commit.
- Commit `nvim-pack-lock.json` for reproducible plugin revisions.
- For the update and rollback procedure, see the "Updates and rollback" section of [doc/vellum.txt](../doc/vellum.txt).
