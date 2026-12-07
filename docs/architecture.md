# Architecture

This page explains how Vellum is put together for contributors who need to change the Lua modules or add an extra. It describes the implemented behavior.

## Layers

| Path | Job |
| --- | --- |
| `lua/vellum/init.lua` | The composition root: `setup()`, hooks, extra resolution, plugin selection, and profile selection. |
| `lua/vellum/config/` | `defaults.lua` and `presets.lua` (data), `merge.lua` (pure merge helpers), and `init.lua` (the assembled config singleton). |
| `lua/vellum/loader/` | `init.lua` (registration, loading, builds, section identity), `triggers.lua` (lazy event/filetype/key/command triggers), `build.lua` (build steps), and `opts.lua` (opts resolution). |
| `lua/vellum/plugins/` | `specs.lua` (the declarative plugin table), `colorschemes.lua` (family and variant data), `runtime/<name>.lua` (imperative configuration for treesitter, telescope, tree, transparent, and the other non-trivial sections), and `theme.lua` (colorscheme startup). |
| `lua/vellum/commands/` | `observability.lua`, `terminal.lua`, `misc.lua`, and `lifecycle.lua`; each module registers one command set. |
| `lua/vellum/ui/` | `float.lua` (the shared float helper), `info.lua`, `config_view.lua`, `lsp_info.lua`, `pickers.lua`, and `profile.lua`. Display only. |
| `lua/vellum/lsp/` | `init.lua` (the section table), `mason.lua` (Mason install/enable/sync), `completion.lua`, `format.lua`, `extra.lua`, and `util.lua` (enabled/formatter/alias normalization). No server registrations. |
| `lua/vellum/core/` | `init.lua` (the baseline loader), `options.lua`, `ui.lua`, `ft.lua`, `keymap.lua`, `symbols.lua`, `utils.lua`, `shell.lua`, `terminal.lua`, `clipboard.lua`, `chdir.lua`, and `shada.lua`. |
| `lua/vellum/extras/` | `init.lua` (resolver and display), `registry.lua`, `lsp.lua`, and `lang/*.lua`. Data only. |
| `lua/vellum/vscode/` | The VS Code profile (`init.lua`) and the core subset it loads (`core.lua`). |
| `lua/vellum/health/` | `init.lua` (aggregation) and `prerequisites.lua` (external tool checks). |
| `lua/vellum/state.lua`, `version.lua` | The runtime singleton and the version/repository metadata. |

Dependencies point downward. `core/` never requires `plugins/`; `ui/` and `commands/` read `state` instead of owning it; and only the composition root connects the layers. `plugins/specs.lua` is the one place that reads `lsp/` and the colorscheme data to build the default table, and building that table has no side effects.

## Boundary rules

1. `config/` holds data and pure functions: defaults, presets, merge, and override. It does not load plugins or register commands.
2. `loader/` registers and loads. `require("vellum.loader")` defines functions only; `register()` is the sole entry point that calls `vim.pack.add()`.
3. `plugins/` holds declarations plus the runtime modules those declarations delegate to. `specs.lua` never requires a plugin at build time.
4. `commands/` orchestrates commands. Each command calls a module's public function and owns no state.
5. `ui/` owns presentation. It reads `state` and returns buffers and windows; it does not own business state.
6. `lsp/` owns the pipeline. Server registrations live in `extras/lang/*`, not in core.
7. `extras/` is data. The resolver depends only on `config/merge`; the composed config is read lazily by the display helpers.
8. `health/` aggregates. Prerequisite checks live in `health/prerequisites.lua`.

## `setup()` order

`require("vellum").setup(opts)` runs once per session (`init.lua`):

1. `extras.resolve(opts.extras)` expands `requires` dependencies and returns one bundle; `config.apply_extras()` writes the bundle into the config. The resolvable extras are applied before the user options, so user tables win.
2. `config.merge(opts)` copies top-level options, merges `lsp`, `groups`, `keymaps`, `hooks`, and `colorschemes`, and resolves the preset into `preset_plugins`.
3. An unknown-preset warning is scheduled.
4. `mapleader` and `maplocalleader` are set only when they are still unset, then the effective values are written back to the config.
5. Symbols are loaded into `state`.
6. `state.lsp` is copied from the extras and user overrides. Core ships no default server table. An enabled registration without the `lsp` extra schedules a warning.
7. `state.colorschemes` is built from the variant data plus user entries.
8. `plugins/specs.lua` builds the default sections; extra and user sections are merged; the include set (preset names plus `enabled_plugins` plus new sections) selects the candidates; `plugin_overrides` mutates only those candidates; `disabled_plugins` removes final names; `state.plugins` is assigned.
9. `hooks.before_core` runs.
10. The active profile's `load_core()` runs. The Neovim profile loads the full core plus the observability, terminal, and misc command sets. The VS Code profile loads `options.lua`, the observability commands, FileType defaults, and keymaps only.
11. User keymaps, `false` removals, and `group_map` are applied. With plugins disabled, the profile mapping is removed too.
12. User FileType callbacks are composed after the defaults and registered.
13. Unless `--noplugin` or `plugins = false`, `loader.register(state.plugins)` registers every effective section and installs lazy triggers. The Neovim profile then registers the lifecycle commands and runs `after_pack()`, which starts the theme. The VS Code profile registers neither and emits `VellumAfter colorscheme` at `VeryLazy` instead.
14. `hooks.after_setup` runs.

A second `setup()` call warns and returns; a failed `setup()` stays retryable.

## Configuration and merge model

`config/merge.lua` is pure. `merge_override(base, override)` walks two tables: nested maps merge recursively, and arrays replace the base array whole. `is_array()` defines an array as a table with consecutive integer keys starting at 1.

`merge_plugin_sections(defaults, user)` handles sections by name. A new name is appended. A known name keeps the default fields, overrides scalar and function fields, deep-merges table `opts`, replaces `opts` whole when `replace = true` is set, and clears it when `opts = false` is set. When user `opts` replaces a default table, the old value is stored as `_default_opts`; `loader/opts.lua` resolves it when the plugin actually loads, so a function can require the plugin's own modules.

Presets live in `config/presets.lua` and are positive plugin lists. `extends` recursively adds the parent's names, and a preset without `extends` starts from an empty set. The built-in `minimal`, `balanced`, `full`, and `vscode` presets live in core; `vscode` is layer 0 and is used by the VS Code profile, not selected automatically. `config.resolve_preset()` returns the merged name list and reports an unknown name, a broken `extends` chain, or a cycle; `config.merge()` warns and falls back to `full`. Parser lists are not inherited through `extends`: a preset with its own list uses it, a preset without one uses the default 26-parser list, and an explicit `treesitter_parsers` option suppresses both the preset list and the extras parser list. Extras append their parsers only when the user did not pass an explicit list. Presets never contribute disabled plugin names.

The extra resolver and the config module no longer require each other. `extras/init.lua` imports `config/merge.lua`; the composition root resolves extras and calls `config.apply_extras()`. This keeps load order explicit and lets either side be tested alone.

## Plugin loader

A **section name** is the public identity everywhere: `loader.load()`, `loader.build()`, `loader.packadd()`, `loader.pack_name()`, the profile, and `:VellumUpdate` all take it. The `vim.pack` repository name (the pack name) is derived inside the loader and never used as a key outside it. The loader keeps one handle per section (`section`, `pack`, `spec`, `plugin`, installed `path`) and one spec per repository.

`loader.register(plugins)` is called by the composition root and is idempotent. It:

- Sorts section names, registers each section and its `dependencies` recursively, and keeps the top-level form of a spec when a repository is both a section and a dependency. Top-level specs sort before dependency specs and before priorities, so `vim.pack` keeps the section spec.
- Marks dependency packs in `state.profile.dependencies` and the plugin profile so they never appear in `:VellumConfig` or the plugin counts.
- Creates the `VellumPack` autocommand group and the `PackChanged` handler before `vim.pack.add()`, so a first install runs its build step.
- Calls `vim.pack.add(specs, { confirm = false, load = ... })`, then installs lazy triggers and the `VimEnter`/`VeryLazy` handling.

For each installed spec, the `load` callback:

- Stores the installed path and real pack name on the handle, runs the section's `init`, and records any colorscheme files under the plugin's `colors/` directory as `state.colorscheme_plugins[<colorscheme>] = <section>`.
- Defines the real load function: `packadd` the dependencies once, `packadd` the plugin, source its `after/plugin` files, resolve `opts`, then run `config(opts)` or `require(main).setup(opts)` when the detected module exposes `setup`. It fires `User VellumAfter <section>` and marks the section loaded.
- Loads the section immediately when `lazy = false` or, with no `lazy` value, when it has no `event`, `ft`, `keys`, or `cmd`. A `lazy` function is evaluated at registration. Otherwise `loader/triggers.lua` records the trigger and wraps the load function.

`loader/triggers.lua` installs keymaps and command proxies immediately, and creates event and `FileType` autocommands after every spec has been registered. Trigger tables are sorted so registration order does not depend on hash order. A command proxy deletes itself before running the real command; a key trigger loads the plugin, marks the trigger, and replays the key.

`loader/build.lua` runs string builds (shell or `:...`) and function builds. `:VellumBuild` loads a section's dependencies and pack, then runs its build step on demand. `PackChanged` install/update events run the same path.

Load failures are caught with `xpcall`, stored in `state.profile.errors`, and do not abort the remaining plugins.

`:VellumUpdate` and `:VellumClean` use `loader.pack_names()` and `loader.managed_packs()`, so `vim.pack` receives pack names even when a section name differs (`mason` → `mason.nvim`). `:VellumUpdate mason/parsers` calls `loader.load("mason")` and `loader.load("treesitter")`; the sync path is therefore the same one used by the normal load triggers.

`VimEnter` records the startup time and fires `User VeryLazy`. The Neovim profile's `after_pack` calls `plugins/theme.lua`'s `start()`, which waits for `VellumAfter transparent` when the transparent section is enabled and for `VeryLazy` otherwise, restores the cached colorscheme from `stdpath("data")/colorscheme`, and applies it through `theme.apply()`. Colorscheme plugin sections are lazy; `theme.apply()` loads their pack through `loader.packadd(section)` without running the section config. The `VellumAfter colorscheme` autocommand installed by the loader fires `VellumLoad` only after a named, non-dashboard buffer is current. The VS Code profile does not load the theme module; it emits `VellumAfter colorscheme` at `VeryLazy` to trigger the same `VellumLoad` path.

## LSP pipeline

Core owns only the pipeline. `lsp/init.lua` merges the section tables from `lsp/mason.lua`, `completion.lua`, `format.lua`, and `extra.lua`; `plugins/specs.lua` adds them to the default plugin table. `state.lsp` comes only from `config.lsp`, which extras and user options build; there is no core server table.

Registrations live in `extras/lang/*.lua`. Each language extra declares `requires = { "lsp" }`, carries the full registration for its server (`enabled`, `setup`, `formatter`, `managed_by_plugin`), and may enable a language plugin through `enabled_plugins` (flutter-tools, rustaceanvim, typst-preview). `extras/lsp.lua` enables the common plugin stack (mason, blink-cmp, null-ls, lspsaga, trouble, fidget) and no server. `emmylua_ls` is an available-but-disabled registration in `lang.lua`; `json-lsp` is the same in `lang.web`. A custom server must provide `setup.cmd` and `setup.filetypes`, because discovery no longer fills them from a built-in table.

`lsp/util.lua` is the only place that normalizes enabled registrations, formatter lists, and Mason package aliases. The Mason section, none-ls, `:VellumLsp`, `:checkhealth vellum`, and the update sync all use it.

`lsp/mason.lua` builds the `mason` section and owns install/enable/sync. It loads on `VellumLoad` (no completion plugin is required), installs the packages of every enabled server and formatter, maps Mason package names through `mason-lspconfig`, injects Blink's LSP capabilities when Blink is available plus `foldingRange.lineFoldingOnly`, and calls `vim.lsp.config()` for each enabled server that is not `managed_by_plugin`. A server is configured before its install starts; when the install succeeds, the loader calls `vim.lsp.enable()` for it, so a first install becomes usable in the same session. A server missing from `mason-lspconfig`'s mapping uses its own name and is configured when `setup.cmd` and `setup.filetypes` are present; a non-Mason command is enabled immediately. `lsp/mason.sync()` installs the packages of enabled registrations after an update and is called by `:VellumUpdate mason`.

`completion.lua` configures blink.cmp with the `default` snippet preset and disables completion for large files and picker buffers. It selects the Lua fuzzy matcher when the native library is missing, so Blink's lazy.nvim build warning does not appear; after a successful native build it removes the plugin's `target/` directory, and a failed build keeps it for debugging. `format.lua` builds none-ls sources from enabled `state.lsp` entries that have a `formatter` and skips a formatter module that cannot be loaded with a warning. It defines `<leader>lf` through `vim.lsp.buf.format()`, preferring the `null-ls` client when it is attached. `extra.lua` adds lspsaga and trouble with their keymaps.

A server whose Mason package is unknown to `mason-lspconfig` falls back to its own name. It is configured when `setup.cmd` and `setup.filetypes` are provided; otherwise Vellum warns and skips it instead of aborting the whole Mason configuration.

## Extras

An extra is a Lua module under `lua/vellum/extras/` that returns a table, or a function that returns one. Language extras live in `lua/vellum/extras/lang/`; `lua/vellum/extras/lsp.lua` is the shared LSP plugin-stack extra. The supported fields are `plugins`, `enabled_plugins`, `requires`, `lsp`, `parsers`, `keymaps`, `groups`, and `disabled_plugins`; formatters belong to the LSP registrations an extra declares.

`extras.resolve(names)` loads each requested module and expands `requires` with a depth-first walk: dependencies merge before their dependent extras, every name resolves once, and a cycle raises an error. It validates the field types and the string lists and merges the results with the pure helpers from `config/merge.lua`: plugin sections use the same section merge as user sections, LSP tables and groups merge recursively, keymaps are forced, and parsers, enabled names, and disabled names are de-duplicated and appended. A module missing from the runtime path warns and is skipped; a module that exists but fails to load raises an error. The composition root applies the bundle before the user options, so user plugin, LSP, keymap, and group settings win. `extras/registry.lua` is display metadata for `:VellumExtras`; the resolver does not read it, and `tests/extras/registry.lua` keeps it in sync with the module tree.

`enabled_plugins` adds existing plugin definitions to the build include set; an unknown name warns and is skipped. A new `plugins` section is enabled automatically, while a same-named section only merges configuration.

## Commands and UI

Each command module exposes `register()` and is idempotent:

- `commands/observability.lua` registers `:VellumInfo`, `:VellumConfig`, `:VellumLsp`, `:VellumExtras`, `:VellumAbout`, and `:VellumHealth`. The core loads it in both profiles.
- `commands/terminal.lua` registers `:VellumTerm` and `:VellumTokei`.
- `commands/misc.lua` registers `:VellumRepeat`, `:VellumView`, `:VellumYank`, `:LspInfo`, and `:VellumColorscheme`.
- `commands/lifecycle.lua` registers `:VellumUpdate`, `:VellumBuild`, `:VellumClean`, `:VellumCheck`, and `:VellumProfile`, plus the update/clean/check logic. The composition root registers it only for a profile that opts in (`lifecycle_commands = true`, currently the Neovim profile).

`ui/float.lua` owns the "create buffer, center a float, apply window options" pattern. `show()` creates a buffer from lines; `open()` reuses an existing buffer, which the profile needs while it renders. Every read-only view goes through one of the two.

## VS Code profile

`lua/vellum/vscode/init.lua` is a separate public entrypoint. It calls the internal `_setup()` with `preset = "vscode"`, the profile keymaps merged under user keymaps, a `before_core` hook that installs the extension clipboard and `vim.notify`, and a profile table. The profile's `load_core()` uses `vellum/vscode/core.lua`; its `after_pack()` emits `VellumAfter colorscheme` at `VeryLazy`. The profile does not set `lifecycle_commands`, so `:VellumUpdate`, `:VellumClean`, `:VellumCheck`, `:VellumBuild`, and `:VellumProfile` are not registered. It accepts `plugins`, `plugin_overrides`, `disabled_plugins`, `keymaps`, `leader`, `localleader`, and `hooks`; it never passes extras, LSP servers, parsers, or colorschemes.

The core `setup()` has no `vim.g.vscode` branch. A consumer chooses the entrypoint explicitly, usually with one `if vim.g.vscode` at the top of `init.lua`. The `vscode` preset lives in core as data, and only the profile uses it.

## State and observability

`state` is the runtime table shared by the layers. It holds only data with more than one reader: `symbols`, `keymap`, `ft`, `plugins` (effective sections), `lsp`, `colorschemes`, `colorscheme_plugins`, `colorscheme`, and `profile` (`plugins`, `plugins_trigger`, `dependencies`, `errors`, `startup_time`). Feature-local values live in the module that owns them: the transparent autocommands in `plugins/runtime/transparent.lua`, the Telescope split helper in `plugins/runtime/telescope.lua`, and the undotree buffer no longer exists because the mapping was removed.

- `:VellumInfo` (`ui/info.lua`) prints version, paths, plugin counts, enabled LSP servers, parser count, and startup time. The counts come from `loader.counts()`.
- `:VellumConfig` (`ui/config_view.lua`) renders a snapshot of the merged config, the active preset and its plugin list, and the effective plugin sections into a read-only Lua buffer.
- `:VellumLsp` (`ui/lsp_info.lua`) and `:VellumExtras` (`extras/init.lua`) render their own slices of state.
- `:VellumProfile` (`ui/profile.lua`) resolves each section to its pack name through the loader, reads installed paths from `site/pack/core/opt` instead of `vim.pack.get()`, caches last-commit dates in one `profile-<hash>.json` per pack root under `stdpath("cache")/vellum/`, and refreshes only repositories whose git metadata changed.
- `:VellumCheck` (`commands/lifecycle.lua`) loads every registered plugin, retries failures once, and returns the passed, failed, and skipped lists.
- `:checkhealth vellum` (`health/init.lua`) aggregates metadata, plugin, LSP, and prerequisite checks; `health/prerequisites.lua` owns the external tool checks.

## Extension points

The supported extension points are the `setup()` tables (`plugins`, `lsp`, `extras`, `preset`, `keymaps`, `ft`, `colorschemes`, `disabled_plugins`, `plugin_overrides`, `hooks`), the `require("vellum.vscode").setup(opts)` profile, new plugin sections, new extra modules registered in `extras/registry.lua` (including the `requires` and `enabled_plugins` fields), and colorscheme entries added through the `colorschemes` option. The public API and its stability rules are stated in [compatibility.md](compatibility.md).

## Tests

Tests are self-contained headless files under `tests/`; the directory mirrors the Lua tree: `tests/config/`, `tests/loader/`, `tests/plugins/`, `tests/commands/`, `tests/ui/`, `tests/extras/`, `tests/core/`, and `tests/health/`. Each file loads `tests/support/init.lua`, prepends the repository to `runtimepath`, asserts, and calls `qa!`. Shared helpers provide the temporary checkout stub (`support.stub_pack`), notification capture, and assertion helpers. `tests/support/` and `tests/fixtures/` are excluded from discovery. Two top-level files guard the harness: `tests/isolation.lua` fails when the process does not use the runner's temporary `stdpath`, and `tests/globals.lua` requires every module and fails when one leaks a global.

`tests/run.sh` discovers every other `tests/**/*.lua` recursively, runs each in a fresh Neovim process with `-u NONE`, and adds `-c "cq"` so a failed assertion makes Neovim exit non-zero. It gives each run a temporary `stdpath` and `NVIM_APPNAME`, so a test never installs or updates a real plugin. Pass file paths to run selected tests: `bash tests/run.sh tests/config/merge.lua`. `CONTRIBUTING.md` lists the commands.
