# Architecture

This page explains how Vellum is put together for contributors who need to change the Lua modules or add an extra. It describes the implemented behavior.

## Layers

| Path | Job |
| --- | --- |
| `lua/vellum/init.lua` | `setup()` orchestration, hooks, and the public `require("vellum")` table. |
| `lua/vellum/vscode/init.lua` | The VS Code profile: a setup wrapper that supplies the vscode preset, host keymaps, and a minimal core loader. |
| `lua/vellum/vscode/core.lua` | The core subset the VS Code profile loads: common options, commands, FileType defaults, and keymaps. |
| `lua/vellum/config.lua` | Defaults, merge primitives, presets, extras intake, and the final merged config. |
| `lua/vellum/state.lua` | The runtime singleton shared by every layer: symbols, keymaps, FileType callbacks, plugin table, LSP table, colorschemes, and profile data. |
| `lua/vellum/core/` | Editor behavior that does not depend on installed plugins: shell environment, options, commands, terminal, FileType defaults, keymaps, clipboard and auto-chdir, platform helpers, and the prerequisite health check. |
| `lua/vellum/plugins/` | The default plugin table, the `vim.pack` loader, lazy triggers, the theme startup, profile, check, lifecycle commands, and the colorscheme registry. |
| `lua/vellum/lsp/` | The common LSP plugin sections, Mason install and enable logic, none-ls sources, lspsaga/trouble, and the `:VellumLsp` view. No server registrations. |
| `lua/vellum/extras/` | The 12 built-in language extras, the `lsp` plugin-stack extra, and their display registry. |
| `lua/vellum/info.lua`, `config_view.lua`, `health.lua` | The read-only observability surfaces behind `:VellumInfo`, `:VellumConfig`, and `:checkhealth vellum`. |
| `lua/vellum/version.lua` | Version, minimum Neovim version, repository URL, and the `vim.pack` identity helpers. |

Dependencies point downward: `core/` must not require `plugins/`, and shared runtime data travels through `state`. The default plugin builder is the main place that reaches sideways: `plugins/config.lua` reads `core/ft.lua` and merges the section tables returned by `lsp/init.lua`. Keep cross-layer reads out of `core/`.

## `setup()` order

`require("vellum").setup(opts)` runs once per session (`init.lua`):

1. `config.merge_extras(opts.extras)` resolves the requested extras (expanding `requires` dependencies first) and writes their plugins, enabled plugin names, LSP registrations, keymaps, groups, parsers, and disabled names into the config, before the user options.
2. `config.merge(opts)` copies top-level options, merges `lsp`, `groups`, `keymaps`, `hooks`, and `colorschemes`, and resolves the preset into `preset_plugins`.
3. An unknown preset warning is scheduled.
4. `mapleader` and `maplocalleader` are set only when they are still unset, then the effective values are written back into the config.
5. Symbols are loaded into `state`.
6. The LSP table is copied from the extras and user overrides; core ships no default server table. The default colorscheme registry is merged the same way.
7. The default plugin table is built, extra and user sections are merged, the include set (preset names plus `enabled_plugins` plus new sections) selects the candidates, `plugin_overrides` mutates only those candidates, `disabled_plugins` removes final names, and `state.plugins` is assigned.
8. `hooks.before_core` runs.
9. The active profile's `load_core()` runs. The Neovim profile uses `core/init.lua`: login-shell environment, basic options, UI options, commands, terminal, FileType defaults, keymaps, clipboard, and auto-chdir. The VS Code profile uses `vellum/vscode/core.lua`: basic options, commands, FileType defaults, and keymaps only.
10. User keymaps, `false` removals, and `group_map` are applied.
11. User FileType callbacks are composed after the defaults and registered.
12. Unless `--noplugin` or `plugins = false`, `plugins/pack.lua` registers every effective section in `state.plugins` with `vim.pack.add()`, then the profile's `after_pack()` runs. The Neovim profile loads `plugins/theme.lua`; the VS Code profile emits `VellumAfter colorscheme` at `VeryLazy` so `VellumLoad` still fires.
13. `hooks.after_setup` runs.

A second `setup()` call warns and returns; a failed `setup()` stays retryable.

## Configuration and merge model

`config.merge_override(base, override)` walks two tables: nested maps merge recursively, and arrays replace the base array whole. A local `is_array()` helper in `config.lua` defines an array as a table with consecutive integer keys starting at 1.

`config.merge_plugin_sections(defaults, user)` handles sections by name. A new name is appended. A known name keeps the default fields, overrides scalar and function fields, deep-merges table `opts`, replaces `opts` whole when `replace = true` is set, and clears it when `opts = false` is set. When a user `opts` function replaces the default table, the old table is stored as `_default_opts`; `plugins/opts.lua` resolves it when the plugin actually loads, so a function can require the plugin's own modules.

Presets live in `config.presets` and are positive plugin lists. `extends` recursively adds the parent's names, and a preset without `extends` starts from an empty set. The built-in `minimal`, `balanced`, `full`, and `vscode` presets live in core; `vscode` is layer 0 and is used by the VS Code profile, not selected automatically. `config.resolve_preset()` returns the merged name list and reports an unknown name, a broken `extends` chain, or a cycle; `config.merge()` warns and falls back to `full`. Parser lists are not inherited through `extends`: a preset with its own list uses it, a preset without one uses the default 26-parser list, and an explicit `treesitter_parsers` option suppresses both the preset list and the extras parser list. Extras append their parsers only when the user did not pass an explicit list. Presets never contribute disabled plugin names.

`config.merge()` rejects a non-list `treesitter_parsers`, copies `plugins` only when it is a table, and falls back to `full` when the preset name is unknown. There is no schema for individual section fields.

`setup()` is idempotent after it succeeds. The initialization flag is only set at the end, so an error while merging options, resolving extras, or loading core leaves `setup()` retryable in the same session.

## Plugin loader

`plugins/pack.lua` is a loader built on the `load` callback of `vim.pack.add(specs, { confirm = false, load = ... })`.

- Every effective section becomes a spec. Sections are collected in sorted name order; dependencies are added recursively as separate specs marked `data.is_dependency`. Top-level specs sort before dependency specs, so `vim.pack` keeps the section spec when a repository is both configured and used as a dependency.
- A section source that already starts with `http` is used as is; otherwise the loader prefixes `https://github.com/`. A trailing `.git` is stripped from the internal name, matching `vim.pack`'s own spec naming. A string `version` is parsed with `vim.version.range()`, and a value that is not a valid range stays as a git ref.
- Section tables are kept in an internal source map; `state.plugins` contains only the effective top-level sections. Dependency specs therefore never appear in `:VellumConfig` or the plugin counts, while `state.profile.dependencies` marks them for the profile and `:VellumCheck`.
- The load callback records colorscheme names found under the plugin's `colors/` directory, returns immediately for dependency specs, and otherwise defines the real load function: `packadd` the dependencies once, `packadd` the plugin, source its `after/plugin` files, resolve `opts`, then run `config(opts)` or `require(main).setup(opts)` when the detected module exposes `setup`. It finishes by firing `User VellumAfter <section>` and marking the plugin loaded.
- Sections reach the loader only after the build include and `disabled_plugins` filter; the loader itself has no per-section enable switch.
- A section loads immediately when it has no `lazy`, `event`, `ft`, `cmd`, or `keys` field, when `lazy = false`, or when a `lazy` function returns false.
- Otherwise the loader registers triggers: `event` values become one-shot autocommands (with `User` handling for `VellumLoad`, `VellumAfter`, and `VeryLazy`), `ft` values become `FileType` autocommands, `keys` installs a mapping that loads the plugin and replays the key, and `cmd` installs a proxy user command that loads the plugin and then re-runs the original command.
- Sections with a `build` field are handled on `PackChanged` install and update events. `:VellumBuild` loads a section's dependencies and plugin, then runs its build step on demand.
- Load failures are caught with `xpcall`, stored in `state.profile.errors`, and do not abort the remaining plugins.
- `VimEnter` records the startup time and fires `User VeryLazy`. The Neovim profile loads `plugins/theme.lua`, which waits for `VellumAfter transparent` (or `VeryLazy` when transparent is absent), restores the cached colorscheme from `stdpath("data")/colorscheme`, and applies it. The `VellumAfter colorscheme` autocommand then fires the `VellumLoad` group only after a named, non-dashboard buffer is current. The VS Code profile does not load the theme module; it emits `VellumAfter colorscheme` at `VeryLazy` to trigger the same `VellumLoad` path.

## LSP pipeline

Core owns only the pipeline. `lsp/init.lua` merges the plugin section tables from `plugins.lua`, `completion.lua`, `format.lua`, and `extra.lua`; `plugins/config.lua` adds them to the default plugin table. `plugins.lua` defines the `mason` section plus the flutter-tools, rustaceanvim, and typst-preview sections; extras select the language plugins through `enabled_plugins`. `state.lsp` comes only from `config.lsp`, which extras and user options build; there is no core server table.

Registrations live in `extras/lang/*.lua`. Each language extra declares `requires = { "lsp" }`, carries the full registration for its server (`enabled`, `setup`, `formatter`, `managed_by_plugin`), and may enable a language plugin through `enabled_plugins` (flutter-tools, rustaceanvim, typst-preview). `extras/lsp.lua` enables the common plugin stack (mason, blink-cmp, null-ls, lspsaga, trouble, fidget) and no server. `emmylua_ls` is an available-but-disabled registration in `lang.lua`; `json-lsp` is the same in `lang.web`. A custom server must provide `setup.cmd` and `setup.filetypes`, because discovery no longer fills them from a built-in table.

When `state.lsp` contains an enabled server but `config.extras` omits `lsp`, setup schedules a warning; a language extra satisfies it through `requires`. `:VellumLsp` lists only the registrations present in `state.lsp`.

`plugins.lua` provides the `mason` section. It loads on `User VellumAfter blink-cmp`, installs the packages of every enabled server and its formatter packages, maps Mason package names through `mason-lspconfig`, injects Blink's LSP capabilities plus `foldingRange.lineFoldingOnly`, and calls `vim.lsp.config()` for each enabled server that is not `managed_by_plugin`. A server is configured before its install starts; when the install succeeds, the loader calls `vim.lsp.enable()` for it, so a first install becomes usable in the same session. A server missing from `mason-lspconfig`'s mapping uses its own name and is configured when `setup.cmd` and `setup.filetypes` are present; a non-Mason command is enabled immediately. `setup.on_attach` is passed through `vim.lsp.config()` and is not called a second time from `LspAttach`. The loader keeps its own configured-server list instead of reading `vim.lsp.config._configs`.

`completion.lua` configures blink.cmp with the `default` snippet preset and disables completion for large files and picker buffers. It selects the Lua fuzzy matcher when the native library is missing, so Blink's lazy.nvim build warning does not appear; after a successful native build it removes the plugin's `target/` directory, and a failed build keeps it for debugging. `format.lua` builds none-ls sources from enabled `state.lsp` entries that have a `formatter` and skips a formatter module that cannot be loaded with a warning. It defines `<leader>lf` through `vim.lsp.buf.format()`, preferring the `null-ls` client when it is attached. `extra.lua` adds lspsaga and trouble with their keymaps. `info.lua` renders `:VellumLsp`.

A server whose Mason package is unknown to `mason-lspconfig` falls back to its own name. It is configured when `setup.cmd` and `setup.filetypes` are provided; otherwise Vellum warns and skips it instead of aborting the whole Mason configuration.

## Extras

An extra is a Lua module under `lua/vellum/extras/` that returns a table, or a function that returns one. Language extras live in `lua/vellum/extras/lang/`; `lua/vellum/extras/lsp.lua` is the shared LSP plugin-stack extra. The supported fields are `plugins`, `enabled_plugins`, `requires`, `lsp`, `parsers`, `keymaps`, `groups`, and `disabled_plugins`; there is no formatter field, because formatters belong to the LSP registrations an extra declares.

`extras.resolve(names)` loads each requested module and expands `requires` with a depth-first walk: dependencies merge before their dependent extras, every name resolves once, and a cycle raises an error. It validates the field types and the string lists (`requires`, `enabled_plugins`, `parsers`, `disabled_plugins`) and merges the results: plugin sections use the same section merge as user sections, LSP tables and groups merge recursively, keymaps are forced, and parsers, enabled names, and disabled names are de-duplicated and appended. A module missing from the runtime path warns and is skipped; a module that exists but fails to load raises an error instead of being reported as unknown. User options merge afterwards, so user plugin, LSP, keymap, and group settings win. `extras/registry.lua` is display metadata for `:VellumExtras`; the resolver does not read it.

`enabled_plugins` adds existing plugin definitions to the build include set; an unknown name warns and is skipped. A new `plugins` section is enabled automatically, while a same-named section only merges configuration. `requires` is what makes `lang.python` pull in the `lsp` extra and its six plugin sections.

## VS Code profile

`lua/vellum/vscode/init.lua` is a separate public entrypoint. It calls the internal `_setup()` with `preset = "vscode"`, the profile keymaps merged under user keymaps, a `before_core` hook that installs the extension clipboard and `vim.notify`, and a profile table. The profile's `load_core()` uses `vellum/vscode/core.lua`; its `after_pack()` emits `VellumAfter colorscheme` at `VeryLazy`. The profile accepts `plugins`, `plugin_overrides`, `disabled_plugins`, `keymaps`, `leader`, `localleader`, and `hooks`; it never passes extras, LSP servers, parsers, or colorschemes.

The core `setup()` has no `vim.g.vscode` branch. A consumer chooses the entrypoint explicitly, usually with one `if vim.g.vscode` at the top of `init.lua`. The `vscode` preset lives in core as data, and only the profile uses it.

## State and observability

`state` is a single table shared by every module. Its main fields are `symbols`, `keymap`, `ft`, `plugins`, `lsp`, `colorschemes`, `colorscheme_plugins`, `colorscheme`, and `profile` (`plugins`, `plugins_trigger`, `plugins_state`, `dependencies`, `errors`, `startup_time`). Code that needs a value another layer produced reads it from `state` rather than requiring that layer.

- `:VellumInfo` (`info.lua`) prints version, paths, plugin counts, enabled LSP servers, parser count, and startup time.
- `:VellumConfig` (`config_view.lua`) renders a snapshot of the merged config, the active preset and its plugin list, and `state.plugins` into a read-only Lua buffer.
- `:VellumLsp` (`lsp/info.lua`) and `:VellumExtras` (`extras.lua`) render their own slices of state.
- `:VellumProfile` (`plugins/profile.lua`) reads installed paths from `site/pack/core/opt` instead of `vim.pack.get()`, caches last-commit dates in one `profile-<hash>.json` per pack root under `stdpath("cache")/vellum/`, and refreshes only repositories whose git metadata changed.
- `:VellumCheck` (`plugins/check.lua`) loads every registered plugin, retries failures once, and returns the passed, failed, and skipped lists.
- `:checkhealth vellum` (`health.lua`) aggregates metadata, plugin, LSP, prerequisite, and Blink fuzzy matcher checks.

## Extension points

The supported extension points are the `setup()` tables (`plugins`, `lsp`, `extras`, `preset`, `keymaps`, `ft`, `colorschemes`, `disabled_plugins`, `plugin_overrides`, `hooks`), the `require("vellum.vscode").setup(opts)` profile, new plugin sections, new extra modules registered in `extras/registry.lua` (including the `requires` and `enabled_plugins` fields), and colorscheme entries added through the `colorschemes` option. The public API and its stability rules are stated in [compatibility.md](compatibility.md).

## Tests

Tests are self-contained headless files: each `tests/<name>.lua` prepends the repository to `runtimepath`, calls `setup()` with its own options, asserts, and calls `qa!` on success. The files cover the smoke surface, leader preservation, section merging, the preset layers and cycle detection, explicit parser lists, extras fixtures, extra `requires` and `enabled_plugins`, built-in extras and the LSP registrations, the `vellum.vscode` profile, the absence of implicit `vim.g.vscode` routing in core, plugin override selection and errors, dependency loading, health, build targets and command registration, and runtime behavior (float centering, setup retry, `:VellumRepeat`, `utils.system`, dependency counts, and the config snapshot). `tests/fixtures/` provides a fake extra tree for the extras tests.

`tests/run.sh` discovers every `tests/*.lua`, runs each in a fresh Neovim process with `-u NONE`, and adds `-c "cq"` so a failed assertion makes Neovim exit non-zero. Each test is isolated because `setup()` can only run once per session and `config`, `state`, options, autocmds, and `runtimepath` are process-global. `CONTRIBUTING.md` lists the commands.
