# Contributing

Thanks for helping Vellum. The core is a Lua library for Neovim `0.12+`; built-in extras are modules in the same repository.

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

CI runs `tests/run.sh` on Linux, macOS, and Windows with Neovim `0.12.6`, plus StyLua and help-tag verification. The runner discovers every `tests/*.lua` file, runs each in a fresh Neovim process with `-u NONE`, and uses `-c "cq"` so a failed assertion exits non-zero. `tests/health.lua` is the `:checkhealth vellum` check. To run one test directly:

```sh
nvim --headless --noplugin -u NONE -c "luafile tests/preset.lua" -c "cq"
```

To add a test, add `tests/<name>.lua` that prepends the repository to `runtimepath`, calls `setup()` with its own options, asserts, and calls `qa!` on success. No CI edit is needed.

## Style

- Lua follows `.editorconfig` and StyLua: 4 spaces, double quotes, 120 columns.
- Use `local` for everything; do not add globals.
- Keep modules explicit and pass collaborators as parameters when two modules would otherwise depend on each other.
- User-visible changes go under `Unreleased` in `CHANGELOG.md`.
- Command, option, and schema changes must update `README.md` and `doc/vellum.txt`; regenerate `doc/tags`.

## Adding an extra

Extras live in `lua/vellum/extras/`:

1. Add `lua/vellum/extras/lang/<name>.lua` for a language extra, or `lua/vellum/extras/<name>.lua` for a host-integration extra. Return a table (or a function that returns one) with optional `plugins`, `enabled_plugins`, `requires`, `lsp`, `parsers`, `keymaps`, `groups`, and `disabled_plugins`.
2. Add the name and a one-line description to `lua/vellum/extras/registry.lua`.
3. Add a test under `tests/` that enables the extra and checks the merged LSP, parser, plugin, keymap, or enabled state.
4. Update the extras list in `README.md` and `doc/vellum.txt` if the public list changed.

Most extras are data. `enabled_plugins` turns existing plugin sections on; `requires` pulls in another extra (every language extra requires `lsp`); a new `plugins` section is enabled automatically. Do not add network calls, host checks, or heavy setup work to an extra module. VS Code-specific behavior belongs in `lua/vellum/vscode/`; the core and extras must not branch on `vim.g.vscode`. A language extra must carry the complete server registration in its own `lsp` table: `enabled`, `setup`, `formatter`, and `managed_by_plugin`. Core has no default server table, so a registration that is not in the extra does not exist.

## Commits and PRs

- Use Conventional Commits, for example `feat(extras): add lang.bash`.
- Keep a PR focused; one feature or fix per PR.
- Include the validation commands you ran and the output summary.
- Breaking changes must be called out in the PR and in the changelog.

## License

By contributing, you agree that your contribution is licensed under the MIT license in `LICENSE`.
