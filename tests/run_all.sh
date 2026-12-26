#!/usr/bin/env bash
# Run every headless test script in tests/ and fail if any of them fails.
#
#   GODOT=/path/to/godot ./tests/run_all.sh
#
# Scripts whose name starts with an underscore are helpers, not tests.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"

if ! command -v "$GODOT" >/dev/null 2>&1; then
	echo "godot not found: set GODOT=/path/to/godot" >&2
	exit 127
fi

# Keep a hung test from blocking CI forever
RUN=""
if command -v timeout >/dev/null 2>&1; then RUN="timeout 900"; fi

fail=0
for test in "$ROOT"/tests/*.gd; do
	name="$(basename "$test")"
	case "$name" in _*) continue ;; esac
	echo
	echo "=== $name ==="
	# shellcheck disable=SC2086
	$RUN "$GODOT" --headless --path "$ROOT" --script "res://tests/$name" || fail=1
done

echo
if [ "$fail" -eq 0 ]; then
	echo "all tests passed"
else
	echo "SOME TESTS FAILED" >&2
fi
exit "$fail"
