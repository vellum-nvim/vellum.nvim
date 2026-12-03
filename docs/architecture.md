# Architecture

This page explains how Vellum is put together for contributors who need to change the Lua modules or add an extra. It describes the implemented behavior.

## Layers

| Path | Job |
| --- | --- |
| `lua/vellum/init.lua` | `setup()` orchestration, hooks, and the public `require("vellum")` table. |
| `lua/vellum/config.lua` | Defaults, merge primitives, presets, extras intake, and the final merged config. |
| `lua/vellum/state.lua` | The runtime singleton shared by every layer: symbols, keymaps, FileType callbacks, plugin table, LSP table, colorschemes, and profile data. |
| `lua/vellum/core/` | Editor behavior that does not depend on installed plugins: shell environment, options, commands, terminal, FileType defaults, keymaps, clipboard and auto-chdir, platform helpers, and the prerequisite health check. |
| `lua/vellum/plugins/` | The default plugin table, the `vim.pack` loader, lazy triggers, profile, check, lifecycle commands, and the colorscheme registry. |
| `lua/vellum/lsp/` | The 16 server entries, the LSP plugin sections, and the `:VellumLsp` view. |
| `lua/vellum/extras/` | The 12 built-in language extra modules and their display registry. |
| `lua/vellum/info.lua`, `config_view.lua`, `health.lua` | The read-only observability surfaces behind `:VellumInfo`, `:VellumConfig`, and `:checkhealth vellum`. |
| `lua/vellum/version.lua` | Version, minimum Neovim version, repository URL, and the `vim.pack` identity helpers. |

Dependencies point downward: `core/` must not require `plugins/`, and shared runtime data travels through `state`. The default plugin builder is the main place that reaches sideways: `plugins/config.lua` reads `core/ft.lua` and merges the section tables returned by `lsp/init.lua`. Keep cross-layer reads out of `core/`.

## `setup()` order

`require("vellum").setup(opts)` runs once per session (`init.lua`):

1. `config.merge_extras(opts.extras)` resolves the requested extras and writes their plugins, LSP overrides, keymaps, groups, parsers, and disabled names into the config, before the user options.
2. `config.merge(opts)` copies top-level options, merges `lsp`, `groups`, `keymaps`, `hooks`, and `colorschemes`, applies the preset, and collects `disabled_plugins`.
3. An unknown preset warning is scheduled.
4. `mapleader` and `maplocalleader` are set only when they are still unset, then the effective values are written back into the config.
5. Symbols are loaded into `state`.
6. The default LSP table is merged with the user's `lsp` overrides; unknown names warn and remain as custom entries. The default colorscheme registry is merged the same way.
7. The default plugin table is built, merged with extra sections and then user sections, `disabled_plugins` is applied, `plugin_overrides` mutates the result, and `state.plugins` is assigned.
8. `hooks.before_core` runs.
9. `core/init.lua` loads the shell environment (unless VS Code), basic options, commands, terminal support, FileType defaults and keymaps into `state`, and miscellaneous behavior.
10. VS Code keymaps, user keymaps, `false` removals, and `group_map` are applied.
11. User FileType callbacks are composed after the defaults and registered.
12. Unless `--noplugin` or `plugins = false`, `plugins/pack.lua` registers every section with `vim.pack.add()`.
13. `hooks.after_setup` runs.

A second `setup()` call warns and returns; a failed `setup()` stays retryable.

## Configuration and merge model

`config.merge_override(base, override)` walks two tables: nested maps merge recursively, and arrays replace the base array whole. A local `is_array()` helper in `config.lua` defines an array as a table with consecutive integer keys starting at 1.

`config.merge_plugin_sections(defaults, user)` handles sections by name. A new name is appended. A known name keeps the default fields, overrides scalar and function fields, deep-merges table `opts`, replaces `opts` whole when `replace = true` is set, and clears it when `opts = false` is set. When a user `opts` function replaces the default table, the old table is stored as `_default_opts`; `plugins/opts.lua` resolves it when the plugin actually loads, so a function can require the plugin's own modules.

Presets live in `config.presets` and contribute a parser list, a disabled-plugin list, or both. An explicit `treesitter_parsers` option suppresses the preset parser list and the extras parser list. Extras always merge first; their parser list is appended only when the user did not pass an explicit list, and disabled names from the preset, extras, and user are unioned rather than overridden.

`config.merge()` rejects a non-list `treesitter_parsers`, copies `plugins` only when it is a table, and falls back to `full` when the preset name is unknown. There is no schema for individual section fields.

`setup()` is idempotent after it succeeds. The initialization flag is only set at the end, so an error while merging options, resolving extras, or loading core leaves `setup()` retryable in the same session.

## Plugin loader

`plugins/pack.lua` is a loader built on the `load` callback of `vim.pack.add(specs, { confirm = false, load = ... })`.

- Every section becomes a spec. Sections are collected in sorted name order; dependencies are added recursively as separate specs marked `data.is_dependency`. Top-level specs sort before dependency specs, so `vim.pack` keeps the section spec when a repository is both configured and used as a dependency.
- A section source that already starts with `http` is used as is; otherwise the loader prefixes `https://github.com/`. A trailing `.git` is stripped from the internal name, matching `vim.pack`'s own spec naming. A string `version` is parsed with `vim.version.range()`, and a value that is not a valid range stays as a git ref.
- Section tables are kept in an internal source map; `state.plugins` contains only top-level sections. Dependency specs therefore never appear in `:VellumConfig` or the plugin counts, while `state.profile.dependencies` marks them for the profile and `:VellumCheck`.
- The load callback records colorscheme names found under the plugin's `colors/` directory, returns immediately for dependency specs, and otherwise defines the real load function: `packadd` the dependencies once, `packadd` the plugin, source its `after/plugin` files, resolve `opts`, then run `config(opts)` or `require(main).setup(opts)` when the detected module exposes `setup`. It finishes by firing `User VellumAfter <section>` and marking the plugin loaded.
- A section loads immediately when it has no `lazy`, `event`, `ft`, `cmd`, or `keys` field, when `lazy = false`, or when a `lazy` function returns false.
- Otherwise the loader registers triggers: `event` values become one-shot autocommands (with `User` handling for `VellumLoad`, `VellumAfter`, and `VeryLazy`), `ft` values become `FileType` autocommands, `keys` installs a mapping that loads the plugin and replays the key, and `cmd` installs a proxy user command that loads the plugin and then re-runs the original command.
- Sections with a `build` field are handled on `PackChanged` install and update events. `:VellumBuild` loads a section's dependencies and plugin, then runs its build step on demand.
- Load failures are caught with `xpcall`, stored in `state.profile.errors`, and do not abort the remaining plugins.
- `VimEnter` records the startup time and fires `User VeryLazy`. The startup colorscheme waits for `VellumAfter transparent` (or `VeryLazy` when transparent is disabled or VS Code is active), restores the cached choice from `stdpath("data")/colorscheme`, and then fires the `VellumLoad` group only after a named, non-dashboard buffer is current.

## LSP pipeline

`lsp/lsp.lua` is a data table of 16 server entries. An entry may contain `enabled`, `setup` (table or function), `formatter` (string or list), and `managed_by_plugin`. No entry is enabled by default. `lsp/init.lua` returns the merged section tables from `plugins.lua`, `completion.lua`, `format.lua`, and `extra.lua`; `plugins/config.lua` adds them to the default plugin table.

`plugins.lua` provides the `mason` section. It loads on `User VellumAfter blink-cmp`, installs the packages of every enabled server and its formatter packages, maps Mason package names through `mason-lspconfig`, injects Blink's LSP capabilities plus `foldingRange.lineFoldingOnly`, and calls `vim.lsp.config()` for each enabled server that is not `managed_by_plugin`. A server is configured before its install starts; when the install succeeds, the loader calls `vim.lsp.enable()` for it, so a first install becomes usable in the same session. A server missing from `mason-lspconfig`'s mapping uses its own name and is configured when `setup.cmd` and `setup.filetypes` are present; a non-Mason command is enabled immediately. `setup.on_attach` is passed through `vim.lsp.config()` and is not called a second time from `LspAttach`. The loader keeps its own configured-server list instead of reading `vim.lsp.config._configs`.

`completion.lua` configures blink.cmp with the `default` snippet preset and disables completion for large files and picker buffers. It selects the Lua fuzzy matcher when the native library is missing, so Blink's lazy.nvim build warning does not appear; after a successful native build it removes the plugin's `target/` directory, and a failed build keeps it for debugging. `format.lua` builds none-ls sources from enabled `state.lsp` entries that have a `formatter` and skips a formatter module that cannot be loaded with a warning. It defines `<leader>lf` through `vim.lsp.buf.format()`, preferring the `null-ls` client when it is attached. `extra.lua` adds lspsaga and trouble with their keymaps. `info.lua` renders `:VellumLsp`.

A server whose Mason package is unknown to `mason-lspconfig` falls back to its own name. It is configured when `setup.cmd` and `setup.filetypes` are provided; otherwise Vellum warns and skips it instead of aborting the whole Mason configuration.

## Extras

An extra is a Lua module under `lua/vellum/extras/lang/` that returns a table, or a function that returns one. The supported fields are `plugins`, `lsp`, `parsers`, `keymaps`, `groups`, and `disabled_plugins`; there is no formatter field, because formatters belong to the LSP entries an extra enables.

`extras.resolve(names)` requires each module in order, validates the field types and parser strings, and merges the results: plugin sections use the same section merge as user sections, LSP tables and groups merge recursively, keymaps are forced, and parsers and disabled names are de-duplicated and appended. A module missing from the runtime path warns and is skipped; a module that exists but fails to load raises an error instead of being reported as unknown. User options merge afterwards, so user plugin, LSP, keymap, and group settings win. `extras/registry.lua` is display metadata for `:VellumExtras`; the resolver does not read it.

## State and observability

`state` is a single table shared by every module. Its main fields are `symbols`, `keymap`, `ft`, `plugins`, `lsp`, `colorschemes`, `colorscheme_plugins`, `colorscheme`, and `profile` (`plugins`, `plugins_trigger`, `plugins_state`, `dependencies`, `errors`, `startup_time`). Code that needs a value another layer produced reads it from `state` rather than requiring that layer.

- `:VellumInfo` (`info.lua`) prints version, paths, plugin counts, enabled LSP servers, parser count, and startup time.
- `:VellumConfig` (`config_view.lua`) renders a snapshot of the merged config and `state.plugins` into a read-only Lua buffer.
- `:VellumLsp` (`lsp/info.lua`) and `:VellumExtras` (`extras.lua`) render their own slices of state.
- `:VellumProfile` (`plugins/profile.lua`) reads installed paths from `site/pack/core/opt` instead of `vim.pack.get()`, caches last-commit dates in one `profile-<hash>.json` per pack root under `stdpath("cache")/vellum/`, and refreshes only repositories whose git metadata changed.
- `:VellumCheck` (`plugins/check.lua`) loads every registered plugin, retries failures once, and returns the passed, failed, and skipped lists.
- `:checkhealth vellum` (`health.lua`) aggregates metadata, plugin, LSP, prerequisite, and Blink fuzzy matcher checks.

## Extension points

The supported extension points are the `setup()` tables (`plugins`, `lsp`, `extras`, `keymaps`, `ft`, `colorschemes`, `disabled_plugins`, `plugin_overrides`, `hooks`), new plugin sections, new extra modules registered in `extras/registry.lua`, and colorscheme entries added through the `colorschemes` option. The public API and its stability rules are stated in [compatibility.md](compatibility.md).

## Tests

Tests are self-contained headless files: each `tests/<name>.lua` prepends the repository to `runtimepath`, calls `setup()` with its own options, asserts, and calls `qa!` on success. The files cover the smoke surface, leader preservation, section merging, presets, explicit parser lists, extras fixtures, built-in extras, health, build targets and command registration, and runtime behavior (float centering, setup retry, `:VellumRepeat`, `utils.system`, dependency counts, and the config snapshot). `tests/fixtures/` provides a fake extra tree for the extras test.

`tests/run.sh` discovers every `tests/*.lua`, runs each in a fresh Neovim process with `-u NONE`, and adds `-c "cq"` so a failed assertion makes Neovim exit non-zero. Each test is isolated because `setup()` can only run once per session and `config`, `state`, options, autocmds, and `runtimepath` are process-global. `CONTRIBUTING.md` lists the commands.
