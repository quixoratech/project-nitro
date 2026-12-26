# Testing

## Running

```sh
GODOT=/path/to/godot ./tests/run_all.sh
```

Every file in `tests/` is a `SceneTree` script; the runner starts each one with
`godot --headless --path . --script res://tests/<name>.gd`. Files starting with `_` are
helpers and are not run. The same thing runs in CI (`.github/workflows/tests.yml`).

A single script can be run on its own:

```sh
godot --headless --path . --script res://tests/save.gd; echo "exit=$?"
```

`tests/boot.gd` additionally accepts `-- --safe` to exercise safe mode.

## How a test reports

`tests/_check.gd` is a small assertion helper. `ok`, `eq`, `near` and `between` record
failures, and `report()` returns the process exit code, so a broken test fails CI
instead of printing a number that nobody reads. `tests/save.gd` and `tests/selftest.gd`
use it; the remaining scripts still print for a human to inspect.

**A runtime error inside a test does not necessarily fail the run.** Godot prints script
errors and carries on; only parse errors and the explicit exit codes fail the process.
Treat any `ERROR:` line in the output as a failure.

## Your save data

Tests run in the same `user://` folder as the real game, so `tests/_userdata.gd` copies
your profile to `user://save.before-tests.json` the first time and then clears
`save.json`/`save.bak`. Copy that file back over `save.json` to restore your progress.
Screenshots go to `user://shots/`.

## What each script covers

| Script | Covers |
|---|---|
| `selftest.gd` | 2-lap race with 3 AI cars, throttle response, upright car, terrain built, save reload |
| `save.gd` | defaults, save round trip, backup creation, junk/out-of-range saves, torn write recovery, menu build from a bad save, profile reset |
| `drive.gd` | both missions driven with real steering instead of teleporting |
| `ghost.gd` | a finished time trial records a ghost, the next one replays it, focus loss pauses |
| `goals.gd` | achievements awarded and paid, profile screen |
| `missions.gd` | mission targets, timeout gives no reward, reset away from the road |
| `modes.gd` | drift, exploration and circuit start and drive; one upgrade purchase |
| `roads.gd` | both cross-country roads driven end to end, world map |
| `perf.gd` | draw calls and triangles at the start line on Low |
| `stress.gd` | all modes, presets, weathers, garage, water, impacts, safe mode |
| `look.gd` | night/dawn screenshots of the valley and desert |
| `boot.gd` | the boot screen reaches the main scene, with and without safe mode |

## Still not covered by an automated test

Touch input on a real device, audio by ear, GPU-only effects (rain, fog, reflections,
glow), other screen shapes, Android export and install, memory, heat, and the frame rate
on real hardware. See `TEST_REPORT.md` for the historical record of what was checked by
hand and `README.md` for the boot screen's safe-mode and erase-save escape hatches.
