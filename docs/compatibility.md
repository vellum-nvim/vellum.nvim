# Compatibility and deprecation policy

Vellum targets Neovim's `vim.pack` workflow and is supported on Linux, macOS, and Windows.

## Compatibility matrix

| Vellum | Neovim | vim.pack | Platforms |
| --- | --- | --- | --- |
| `0.3.x` | `0.13.0` or newer | required | Linux, macOS, Windows |
| later `0.x` | latest stable Neovim at release time | required | same platforms |

- `vim.pack` is still experimental in Neovim. A Neovim release that changes it may require a Vellum minor release even if Vellum's own API is unchanged.
- The minimum Neovim version is declared in `lua/vellum/version.lua` and checked by `:checkhealth vellum`.
- The starter and extras work the same on all three platforms.
- vscode-neovim support is the separate `require("vellum.vscode").setup(opts)` profile. It selects the `vscode` preset, installs the VS Code keymaps, clipboard, and notifications, and loads only the core subset it needs: common options, the read-only observability commands (`:VellumInfo`, `:VellumConfig`, `:VellumLsp`, `:VellumExtras`, `:VellumAbout`, `:VellumHealth`), FileType defaults, and keymaps. It never loads extras, LSP, parsers, the standalone UI, shell sync, the clipboard option, auto-chdir, or the theme, and it does not register the terminal, misc, or lifecycle commands. The core `setup()` does not branch on `vim.g.vscode`.
- Presets are positive plugin lists. A plugin excluded by a preset is absent from `state.plugins`; it is not reported as disabled.
- No LSP server is registered by default. A language extra requires the `lsp` extra, enables the common LSP plugin stack, and carries its server registration. `emmylua_ls` and `json-lsp` are available-but-disabled registrations in `lang.lua` and `lang.web`.
- The built-in extras count is 13: 12 language extras and `lsp`.

## Breaking changes

- Vellum follows Semantic Versioning after `1.0.0`.
- While the version stays in `0.x`, a minor release may contain a documented breaking change. Every one is listed under `Changed` in `CHANGELOG.md` with a migration note.
- Patch releases do not intentionally break the public API: `setup()` options, command names, `extras` names, and the plugin section schema.
- Deprecations are announced in `CHANGELOG.md` at least one minor release before removal, when practical.

The Neovim `0.13` requirement is a documented `0.x` breaking change:

- Vellum `0.3.0` and later require Neovim `0.13.0` or newer. Update Neovim before updating Vellum; `:checkhealth vellum` reports whether the running Neovim meets the minimum.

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

The structure refactor is a documented `0.x` breaking change:

- The internal module tree was rebuilt: `config/`, `loader/`, `commands/`, `ui/`, and `health/` are new; `plugins/pack.lua`, `plugins/config.lua`, `plugins/profile.lua`, `plugins/lifecycle.lua`, `plugins/check.lua`, `plugins/opts.lua`, `plugins/utils.lua`, `lsp/plugins.lua`, `lsp/info.lua`, `core/basic.lua`, `core/commands.lua`, `core/health.lua`, `core/miscellaneous.lua`, `info.lua`, `config_view.lua`, `health.lua`, and `extras.lua` are removed. No compatibility shims are kept; only the surfaces listed under [Public API](#public-api) are supported.
- The loader uses the plugin section name as its only public identity; `vim.pack` repository names are derived internally. This is an internal contract, but integrations that required `vellum.plugins.pack` directly must move to the documented commands.
- The colorscheme variant ids are stable labels without emoji: `everforest-dark 👀💚` is now `everforest-dark` and `everforest-light 👀💚` is now `everforest-light`. `label` is display-only. A cache written by an older version warns at startup and falls back to the configured default.
- The VS Code profile registers the observability commands only; terminal, misc, and lifecycle commands are not available there.
- The `<leader>uu` undotree mapping is removed. Vellum never bundled the `undotree` plugin, so the mapping could not work in the default configuration; define it in your own keymaps with your own plugin section.
- `state.startup_time`, `state.undotree_buffer`, `state.telescope_split`, `state.transparent_augroup`, `state.transparent_autocmd`, and `state.profile.plugins_state` are removed. These were internal or feature-local values; the public observability commands are unchanged.
- The `transparent` section still patches `vim.api.nvim_get_hl` and `vim.api.nvim_set_hl` while it is active. The patch is isolated in `lua/vellum/plugins/runtime/transparent.lua`; call `require("vellum.plugins.runtime.transparent").restore()` to remove it.
- `:VellumUpdate` and `:VellumClean` now pass `vim.pack` repository names to `vim.pack.update()`/`vim.pack.del()`, so plugins whose section name differs from the repository name are updated correctly. `:VellumUpdate mason`, `:VellumUpdate parsers`, and the post-update sync now run.

To upgrade an existing `0.1.x` configuration:

1. Update Neovim to `0.13.0` or newer, then update the Vellum checkout and restart Neovim.
2. Replace a `colorscheme` option or a previous selection that used an old everforest id with `everforest-dark` or `everforest-light`.
3. Move any direct `require` of a removed internal module to the documented command or option; no compatibility shim is provided.
4. Re-add a personal undotree mapping if you relied on `<leader>uu`.
5. Use `:VellumInfo`, `:VellumConfig`, and `:checkhealth vellum` to confirm the new layout before removing backups.

## Public API

The supported surface is:

- `require("vellum").setup(opts)` and the options documented in `:help vellum`.
- `require("vellum.vscode").setup(opts)` and the profile options documented in `:help vellum-vscode`.
- The preset names `full`, `balanced`, `minimal`, and `vscode`.
- The commands listed in `:help vellum-commands`.
- The plugin section schema and `opts` function signature.
- The `extras = { "..." }` names listed by `:VellumExtras`, and the extra fields documented in `:help vellum-extras` (`plugins`, `enabled_plugins`, `requires`, `lsp`, `parsers`, `keymaps`, `groups`, `disabled_plugins`).

Internals under `lua/vellum/config/`, `lua/vellum/loader/`, `lua/vellum/plugins/`, `lua/vellum/commands/`, `lua/vellum/ui/`, `lua/vellum/core/`, `lua/vellum/lsp/`, `lua/vellum/health/`, and `lua/vellum/extras/lang/` are not a stable API unless documented here. The same applies to the internals of `lua/vellum/vscode/`; its public surface is the `setup()` options and the behavior described in `:help vellum-vscode`.

## Pinning

- Pin Vellum with `vim.pack.add({ ..., version = vim.version.range("0.3") })` or an exact tag/commit.
- Commit the lockfile at the path from the `'packlockfile'` option (by default `nvim-pack-lock.json`) for reproducible plugin revisions.
- For the update and rollback procedure, see the "Updates and rollback" section of [doc/vellum.txt](../doc/vellum.txt).
