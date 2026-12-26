# Manual verification log

**This is a historical record of what was checked by hand during development, phase by
phase. It is not a test suite and it is not up to date.** For how to run the automated
tests and what they cover, see [TESTING.md](TESTING.md). Entries below describe the
build at the time they were written; several "not verified" notes are still true.

## Verified (Godot 4.8, Linux)
tests/selftest.gd (headless): 2-lap race with 3 AI finishes; save and reload. It used to reset your save (tests now keep a backup, see TESTING.md).
tests/modes.gd (software OpenGL): drift, exploration and circuit start and drive; one upgrade purchase; menu and HUD screenshots checked.
## Not verified
Sound by ear, garage screen, orb pickup, drift scoring, water and collision effects, rain/fog looks on a GPU, touch input, other screen shapes, Android run/export (no preset or SDK), FPS, memory, heat.
Godot reports 4 leaked objects when the self-test quits.
## Phase 3
The closing on your phone was not reproduced, so its cause is unknown. tests/stress.gd runs all modes, presets, weathers, garage, water, impacts and safe mode headless. Terrain detail was reduced from 16 to 12 cells per chunk.
## Phase 4
Headless race, save/load and all-mode stress tests pass. Menu and night race rendered with Mesa softpipe; the llvmpipe software driver crashes (illegal instruction) on this project on the test machine, also with the Phase 3 build, cause not found. Jumps, checkpoint rush balance, rival behaviour and phone performance are not verified.
## Phase 5
tests/roads.gd drives both cross roads end to end (headless); race, save/load and all-mode tests pass. World map and bridge approach rendered with Mesa softpipe. Phone performance, landmark placement by eye and the map start buttons are not verified.
## Phase 6
At the start line on Low (software renderer): triangles 18.2k to 15.3k, draw calls about the same (113 to 115). Race, roads and all-mode tests pass. Phone FPS, auto resolution, distant terrain seams and beeps are not verified.
## Phase 7
Damage on a forced impact, two achievements, save reload, race, road and mode tests pass; menu and profile rendered at 1280x720. Steering feel, low-health behaviour and other screen shapes are not verified.
## Phase 8
tests/missions.gd teleports to each target: both missions complete and pay, and running out of time ends with no reward. Whether the time limits are fair and flags are clear of rocks when driven is not verified.
## Phase 9 (quality pass)
tests/drive.gd drives both missions with real steering: off-road 37 s of 65, delivery 61 s (45 s start, +25 per stop). A simple driver is not a person on touch buttons. Reset away from the ring now keeps your position (tested).
## Phase 10
tests/ghost.gd: a finished time trial records a ghost, the next one replays it, and the focus-lost signal pauses the race. Ghost appearance and real Android app switching are not verified.
## Final run
All headless scripts in tests/ and a boot of the exported game pack ran with no script errors. The APK signature verifies; it holds arm64 and 32-bit libraries. The APK has NOT been installed or run on any Android device: startup, touch, sound, FPS, memory and heat are unverified.
## Version 1.2
Headless race, roads and all-mode tests pass; valley, desert, water, start gate rendered with Mesa softpipe. At the start line on Low: 28k triangles (was 15k). Not run on a phone by us: FPS, shadows and reflection on Mali, heat.
