# Testing

## Running

```sh
GODOT=/path/to/godot ./tests/run_all.sh
```

Every file in `tests/` is a `SceneTree` script; the runner starts each one with
`godot --headless --path . --script res://tests/<name>.gd`. Files starting with `_` are
helpers and are not run. The same thing runs in CI (`.github/workflows/tests.yml`).

Before running anything, CI parses every tracked `.gd` file with
`godot --headless --path . --check-only --script res://<file>`. A script that nothing
references is never compiled by the import step, so a type error in `tests/drive.gd` can
otherwise sit in the tree until a test happens to load it.

When a script fails, the runner re-echoes its `FAIL` / `SCRIPT ERROR` / `ERROR:` lines as
a GitHub Actions `::error` annotation, so the reason appears in the checks UI and can be
read through the API without the raw log. A script that passes but still logged `ERROR:`
lines gets a `::warning` annotation instead, because Godot prints script errors and
carries on: the exit code alone does not prove a call worked. Leaked-RID lines from
quitting with nodes alive are filtered out of that check; `save.gd`'s "Parse JSON
failed" lines are deliberate, since that test feeds the loader broken files.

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
errors and carries on; the runner therefore treats a non-zero exit *or* a `SCRIPT ERROR` /
`Parse Error` line as a failure, and the exit code of `report()` decides the rest. Treat
any other `ERROR:` line in the output as a failure too.

## The render check

The headless runner uses a dummy renderer: it compiles no shaders and draws nothing,
so a broken shader passes every test above and shows up as a magenta screen on a
phone. `.github/workflows/render.yml` is the answer to that. It runs the real project
on llvmpipe under Xvfb, drives a night race in the rain at the top preset, fails on
any `SHADER ERROR` or shader compile failure, and uploads the frames it drew as the
`screenshots` artifact. Run it locally with:

```sh
xvfb-run -a -s "-screen 0 1280x720x24" \
  ./godot --path . --rendering-driver opengl3 --script res://tests/render.gd
```

## Your save data

Tests run in the same `user://` folder as the real game, so `tests/_userdata.gd` copies
your profile to `user://save.before-tests.json` the first time and then clears
`save.json`/`save.bak`. Copy that file back over `save.json` to restore your progress.
Screenshots go to `user://shots/`.

## What each script covers

| Script | Covers |
|---|---|
| `selftest.gd` | 2-lap race with 3 AI cars, throttle moves the car, terrain built, save reload |
| `save.gd` | defaults, save round trip, backup creation, junk/out-of-range saves, torn write recovery, menu build from a bad save, profile reset |
| `drive.gd` | both missions driven with real steering instead of teleporting |
| `ghost.gd` | a finished time trial records a ghost, the next one replays it, focus loss pauses |
| `goals.gd` | achievements awarded and paid, profile screen |
| `missions.gd` | mission targets, timeout gives no reward, reset away from the road |
| `modes.gd` | drift, exploration and circuit start and drive; one upgrade purchase |
| `roads.gd` | both cross-country roads driven end to end, world map |
| `perf.gd` | draw calls and triangles at the start line on Low |
| `stress.gd` | all modes, presets, weathers, garage, water, impacts, safe mode |
| `world_rules.gd` | the closest building the city placement actually produced must be clear of the racing line by half its footprint plus the road; the victory and defeat pages are built and must leave two buttons and a startable race |
| `rescue.gd` | the pixel budget arithmetic for 720p, 1080p and 1440p screens; a stubbed 4 fps run that has to end at the rescue floor (half resolution, no shadows, no bloom, no grading, no FXAA) and then let go after 8 s at 60 fps; and that 20 fps costs resolution before it costs the preset |
| `budget.gd` | draw items, distinct meshes and materials, nodes, bodies and shapes at Low, Medium and Ultra, plus engine-reported script time; fails if any of those grow past the measured budget |
| `ground.gd` | a ray dropped across the built map finds ground where the terrain function says it is, a car settles at nine mid-map points without falling through, and no boulder sits inside 18 m of the road |
| `nitro.gd` | the boost moves the car on its own with the throttle released |
| `hud.gd` | every on-screen pad is inside the viewport at three screen shapes |
| `settings.gd` | the settings Back button exists, is on screen and is the last child drawn |
| `boot.gd` | boot screen, splash-free start, safe mode |
| `city.gd` | the neon quarter builds and its silhouettes are instanced |
| `render.gd` | the real renderer at Ultra, night and rain, failing on any shader error |
| `look.gd` | night/dawn screenshots of the valley and desert |
| `boot.gd` | the boot screen reaches the main scene, with and without safe mode |
| `settings.gd` | every graphics option through its arrows: quality presets, AA, FPS switch, weather, time of day |
| `city.gd` | the neon quarter: seven silhouettes instanced, detailed, on the ground and clear of the racing line |
| `render.gd` | a night race in the rain at the top preset, so every shader compiles and draws; saves screenshots when a GPU exists |

## Still not covered by an automated test

Touch input on a real device, audio by ear, GPU-only effects (rain, fog, reflections,
glow), other screen shapes, installing and playing the APK on a phone, memory, heat, and
the frame rate on real hardware. The APK *build* is covered: CI exports it, checks that it
is signed, that both ABIs are present and that no tests or signing material leaked into
it. See `TEST_REPORT.md` for the historical record of what was checked by
hand and `README.md` for the boot screen's safe-mode and erase-save escape hatches.
