#!/usr/bin/env bash
# Run every self-contained test under tests/ in an isolated Neovim instance.
#
# Each test file calls `qa!` on success; `-c "cq"` makes a failed assertion
# exit non-zero. The runner provides a throwaway `stdpath` and `NVIM_APPNAME`
# so a test can never install or update a real plugin.

set -euo pipefail

cd "$(dirname "$0")/.."

nvim_bin="${NVIM:-nvim}"

if [ "$#" -gt 0 ]; then
    test_files=("$@")
else
    test_files=()
    while IFS= read -r test_file; do
        test_files[${#test_files[@]}]="$test_file"
    done < <(find tests -name '*.lua' ! -path 'tests/support/*' ! -path 'tests/fixtures/*' | sort)
fi

work="$(mktemp -d)"
work_abs="$(cd "$work" && { pwd -W 2>/dev/null || pwd -P; })"
export NVIM_APPNAME="vellum-test-$$"
export XDG_CONFIG_HOME="$work_abs/config"
export XDG_DATA_HOME="$work_abs/data"
export XDG_CACHE_HOME="$work_abs/cache"
export XDG_STATE_HOME="$work_abs/state"
trap 'rm -rf "$work"' EXIT

total=0
failed=0

for test_file in "${test_files[@]}"; do
    case "$test_file" in
        tests/support/* | tests/fixtures/*) continue ;;
    esac

    total=$((total + 1))
    echo "==> ${test_file}"

    if ! "$nvim_bin" --headless -u NONE -c "luafile $test_file" -c "cq"; then
        failed=$((failed + 1))
    fi
done

if [ "$total" -eq 0 ]; then
    echo "no tests found under tests/" >&2
    exit 1
fi

if [ "$failed" -ne 0 ]; then
    echo "${failed} of ${total} test(s) failed" >&2
    exit 1
fi

echo "${total} test(s) passed"
