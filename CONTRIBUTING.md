# Contributing

Thanks for helping Vellum. The core targets Neovim `0.13+` and is written in Lua; built-in extras are modules in the same repository.

## Development setup

```sh
git clone git@github.com:vellum-nvim/vellum.nvim.git
cd vellum.nvim
bash tests/run.sh
```

Use a local checkout with the starter by setting `VELLUM_SOURCE`:

```sh
VELLUM_SOURCE="$PWD" nvim
```

## Before opening a PR

Run the full local checks:

```sh
stylua --check lua tests
bash tests/run.sh
```

`bash scripts/check.sh` runs the same checks plus help-tag and `:checkhealth vellum` verification.

CI runs `tests/run.sh` on Linux, macOS, and Windows with Neovim `0.13.0` and checks StyLua, help tags, and `:checkhealth vellum`. The runner discovers every `tests/**/*.lua` recursively, except `tests/support/` and `tests/fixtures/`, and runs each in a fresh Neovim process with `-u NONE`. Each process receives a temporary `stdpath` and `NVIM_APPNAME`, so a test never installs or updates a real plugin. `-c "cq"` makes a failed assertion exit non-zero.

To run selected tests:

```sh
bash tests/run.sh tests/config/merge.lua tests/loader/identity.lua
```

To add a test, create a file under the directory that matches the module under test (`tests/config/`, `tests/loader/`, `tests/plugins/`, `tests/commands/`, `tests/ui/`, `tests/extras/`, `tests/core/`, or `tests/health/`), load `tests/support/init.lua`, assert, and finish with `support.finish("<name>")`. Use `support.forbid_install()` for configuration tests and `support.stub_pack()` when a test needs plugin sections without touching a real pack. No CI edit is needed.

## Style

- Lua follows `.editorconfig` and StyLua: 4 spaces, double quotes, 120 columns.
- Use `local` for everything; do not add globals.
- Keep modules explicit and pass collaborators as parameters when two modules would otherwise depend on each other.
- A module must not install plugins, register commands, or create autocommands when it is required. Registration goes through the composition root (`lua/vellum/init.lua`) or an explicit `register()`/`start()` call.
- User-visible changes go under `Unreleased` in `CHANGELOG.md`.
- Command, option, and schema changes must update `doc/vellum.txt` and the owning page (`README.md` or a guide under `docs/`); regenerate `doc/tags`.

## Adding an extra

Extras live in `lua/vellum/extras/`:

1. Add `lua/vellum/extras/lang/<name>.lua` for a language extra, or `lua/vellum/extras/<name>.lua` for a host-integration extra. Return a table (or a function that returns one) with optional `plugins`, `enabled_plugins`, `requires`, `lsp`, `parsers`, `keymaps`, `groups`, and `disabled_plugins`.
2. Add the name and a one-line description to `lua/vellum/extras/registry.lua`.
3. Add a test under `tests/extras/` that enables the extra and checks the merged LSP, parser, plugin, keymap, or enabled state. `tests/extras/registry.lua` fails when a module and the registry drift apart.
4. Update the extras list in `docs/plugins.md` and `doc/vellum.txt` if the public list changed.

Most extras are data. `enabled_plugins` turns existing plugin sections on; `requires` pulls in another extra (every language extra requires `lsp`); a new `plugins` section is enabled automatically. Do not add network calls, host checks, or heavy setup work to an extra module. VS Code-specific behavior belongs in `lua/vellum/vscode/`; the core and extras must not branch on `vim.g.vscode`. A language extra must carry the complete server registration in its own `lsp` table: `enabled`, `setup`, `formatter`, and `managed_by_plugin`. Core has no default server table, so a registration that is not in the extra does not exist.

## Commits and PRs

- Use Conventional Commits, for example `feat(extras): add lang.bash`.
- Keep a PR focused; one feature or fix per PR.
- Include the validation commands you ran and the output summary.
- Breaking changes must be called out in the PR and in the changelog.

## License

By contributing, you agree that your contribution is licensed under the MIT license in `LICENSE`.
