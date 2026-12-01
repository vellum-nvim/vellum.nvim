# Contributing

Thanks for helping Vellum. The core is a Lua library for Neovim `0.12+`; built-in extras are data modules in the same repository.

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

1. Add `lua/vellum/extras/lang/<name>.lua` returning a table with optional `plugins`, `lsp`, `parsers`, `keymaps`, `groups`, and `disabled_plugins`.
2. Add the name and a one-line description to `lua/vellum/extras/registry.lua`.
3. Add a test under `tests/` that enables the extra and checks the merged LSP, parser, or plugin state.
4. Update the extras list in `README.md` and `doc/vellum.txt` if the public list changed.

An extra is data, not a plugin. Do not add network calls or heavy setup work to an extra module.

## Commits and PRs

- Use Conventional Commits, for example `feat(extras): add lang.bash`.
- Keep a PR focused; one feature or fix per PR.
- Include the validation commands you ran and the output summary.
- Breaking changes must be called out in the PR and in the changelog.

## License

By contributing, you agree that your contribution is licensed under the MIT license in `LICENSE`.
