#!/usr/bin/env bash
# Run every headless test script in tests/ and fail if any of them fails.
#
#   GODOT=/path/to/godot ./tests/run_all.sh
#
# Scripts whose name starts with an underscore are helpers, not tests.
# On GitHub Actions the reason for a failure is echoed as an ::error annotation, so it
# shows up in the checks UI instead of only in the raw log.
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
passed=0
failed=""
# Numbers that describe what the game costs, collected from any test that prints them
BUDGET=""
OUT="$(mktemp)"

for test in "$ROOT"/tests/*.gd; do
	name="$(basename "$test")"
	case "$name" in _*) continue ;; esac
	echo
	echo "=== $name ==="
	# shellcheck disable=SC2086
	$RUN "$GODOT" --headless --path "$ROOT" --script "res://tests/$name" >"$OUT" 2>&1
	status=$?
	cat "$OUT"
	got="$(grep '^BUDGET ' "$OUT" | tr '\n' ';' | cut -c1-2500)"
	if [ -n "$got" ]; then BUDGET="$BUDGET $got"; fi
	# A script that fails to compile can exit 0, so check the output too
	if [ "$status" -ne 0 ] || grep -qE 'SCRIPT ERROR|Parse Error' "$OUT"; then
		fail=1
		failed="$failed $name"
		reason="$(grep -E 'FAIL |SCRIPT ERROR|Parse Error|ERROR:' "$OUT" | head -4 | tr '\n' ' ' | cut -c1-600)"
		if [ -z "$reason" ]; then
			reason="exit $status, last line: $(tail -2 "$OUT" | tr '\n' ' ' | cut -c1-400)"
		fi
		echo "::error title=tests/$name failed (exit $status)::$reason"
	else
		passed=$((passed + 1))
		# Godot prints script errors and carries on, so a clean exit code can still
		# hide a broken call. Say so as a warning: it does not fail the run, but it
		# is visible in the checks API.
		# Godot reports leaked RIDs and "resources still in use" on every exit from a
		# test that quits with nodes alive. That is the harness, not the game, so it
		# is filtered: otherwise it buries the errors that matter.
		real="$(grep -E 'ERROR:' "$OUT" | grep -vE 'resources still in use at exit|RID allocations of type|leaked at exit')"
		if [ -n "$real" ]; then
			reason="$(echo "$real" | head -3 | tr '\n' ' ' | cut -c1-600)"
			echo "::warning title=tests/$name logged errors while passing::$reason"
		fi
	fi
done

rm -f "$OUT"

# A job notice is readable from the checks API, which the raw log is not
if [ -n "$BUDGET" ]; then echo "::notice title=cost budget::$(echo "$BUDGET" | cut -c1-6000)"; fi
echo
echo "$passed scripts passed; failed:$failed"
if [ "$fail" -eq 0 ]; then
	echo "all tests passed"
else
	echo "SOME TESTS FAILED" >&2
fi
exit "$fail"
