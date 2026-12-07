#!/usr/bin/env bash
# Run the same checks as CI, in the same order.
set -euo pipefail

cd "$(dirname "$0")/.."

nvim_bin="${NVIM:-nvim}"

# Git Bash does not execute a Mason-installed `stylua.cmd` by its bare name,
# so try the usual executable names when the first lookup cannot run.
stylua_bin="${STYLUA:-}"
if [ -z "$stylua_bin" ]; then
    for candidate in stylua stylua.cmd stylua.exe; do
        if command -v "$candidate" >/dev/null 2>&1 && "$candidate" --version >/dev/null 2>&1; then
            stylua_bin="$candidate"
            break
        fi
    done
fi
if [ -z "$stylua_bin" ]; then
    echo "stylua was not found; install it or set STYLUA to its path" >&2
    exit 1
fi

"$stylua_bin" --check lua tests
bash tests/run.sh

"$nvim_bin" --headless -u NONE -c "helptags doc" -c "qa!"
if ! git diff --quiet -- doc/tags; then
    echo "doc/tags is stale; regenerate it with:" >&2
    echo "  nvim --headless -u NONE -c 'helptags doc' -c 'qa!'" >&2
    git diff -- doc/tags
    exit 1
fi

"$nvim_bin" --headless -u NONE \
    -c "lua vim.opt.rtp:append(vim.fn.getcwd())" \
    -c "checkhealth vellum" \
    -c "qa!"

echo "all checks passed"
