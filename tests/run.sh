#!/usr/bin/env bash
# Run every self-contained test under tests/.
#
# Each `tests/<name>.lua` prepends the repository to the runtime path, calls
# `setup()` with its own options, asserts, and calls `qa!` on success. Adding a
# test file is enough; no CI or script change is needed.

set -euo pipefail

cd "$(dirname "$0")/.."

nvim_bin="${NVIM:-nvim}"
shopt -s nullglob

test_files=(tests/*.lua)
if [ "${#test_files[@]}" -eq 0 ]; then
    echo "no tests/*.lua files found" >&2
    exit 1
fi

total=0
failed=0

for test_file in "${test_files[@]}"; do
    total=$((total + 1))
    echo "==> ${test_file}"

    # The test exits with `qa!` when it passes. If it fails, the following
    # `-c "cq"` runs and makes Neovim exit non-zero. `-u NONE` keeps each test
    # isolated from the user's config; the test bootstraps Vellum itself.
    if ! "$nvim_bin" --headless --noplugin -u NONE -c "luafile $test_file" -c "cq"; then
        failed=$((failed + 1))
    fi
done

if [ "$failed" -ne 0 ]; then
    echo "${failed} of ${total} test(s) failed" >&2
    exit 1
fi

echo "${total} test(s) passed"
