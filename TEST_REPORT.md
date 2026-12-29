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
## Version 1.7
`tests/ground.gd` is new and exists because of the report in this release. It asks the
physics server, not the game: a ray dropped from just above the expected surface at
every point of a 7 x 20 grid over the built map has to land, and a car left to settle
at nine mid-map points has to stay on the ground. It also reads the rock ring and fails
if any boulder sits closer than 18 m to the road. It passes on `92415dd` and on the
merged `ba3e575`, and the rest of the suite, the APK job and the render job are green on
both.

The rest is not verified. Nobody has looked at this build: the new rocks, the moved
boulder ring and the water mirror being gone on a phone have not been seen rendered, on
a device or here, and the adaptive tuner has never run against a real frame rate.
## Version 1.8 (optimisation)
`tests/budget.gd` is new. It walks the scene at Low, Medium and Ultra and prints what
the game costs; `tests/run_all.sh` collects those lines into the job notice, so they are
readable from the checks API. Before and after, same runner and same instrument:

- draw items 507 -> 382, distinct meshes 466 -> 329, materials 223 -> 59, nodes
  1415 -> 1219, physics bodies 210 -> 139, script time per physics frame 1.01 -> 0.87 ms.
- Collision shapes are unchanged at 598, and the instanced object count went up by 32
  because blocks and flags became instances: that is the same world drawn with less
  per-object cost, not a smaller one.

Not verified: no phone, no GPU, and the headless harness reports zero draw calls because
the dummy renderer draws nothing — the "draw item" column is a count of visible geometry
in the tree, which is a lower bound on submissions per pass, not a measurement of them.
The 4096 -> 2048 shadow atlas change is arithmetic on the texture size; the headless run
takes the desktop path, so it does not appear in the memory figure above. Whether any of
this is enough on a 2 GB phone is unknown until it is installed on one.
## Version 1.10
`tests/rescue.gd` is new and covers the two things a headless render cannot show:

- the pixel budget's arithmetic for 720p, 1080p and 1440p at every preset and both device
  classes (a 1440p screen must never be handed more than 1.6 MP, a 720p screen must not be
  held below 0.95 at Ultra, and a low-memory device must be held further back than a roomy
  one at every preset);
- a run with the frame rate stubbed to 4 fps, which has to end at the rescue floor within
  the countdown plus the fuse (half resolution, no shadows, no bloom, no grading, no FXAA),
  and then let go after 8 s at 60 fps.

What it does not cover: whether this fixes the 1-4 fps report. The `SubViewport` left
updating and the three 1.9 experiments are the only explanations available from the code,
and no phone here can confirm which of them was responsible.
## Version 1.11
`tests/rescue.gd` gained two stages: at 20 fps with resolution still to give, the preset
must not move (the governor's ration is spent with `scale_changes = 999`, so any change
would have to come from the tuner); at 20 fps with the scale pinned to 0.35 it must move.
The device report is checked for its `gpu:` and `preset:` lines.

Still not covered, and still the reason the 1–4 fps report is a hypothesis rather than a
diagnosis: no phone, no GPU, no driver. The crash itself — whatever Android said — is not
reproducible here either; 1.11 removes the two things in this codebase that can plausibly
crash a mobile GLES driver (framebuffer reallocations in a loop, and bloom on a device
that has not proved it can draw it) and adds the report that will name the next one.
## Version 1.12
`rescue.gd` also checks that a second `apply_quality()` with nothing changed neither moves
the render scale nor reallocates the shadow atlas (2048 at Ultra on a phone).

Not covered: the crash. The step marks and the device report exist precisely because this
cannot be reproduced without the device; the next report will contain the stage name, the
GPU and the renderer.
## Version 1.13
`tests/world_rules.gd` is new. It reads `world.city_min_clearance` — the distance from the
road of the closest building the placement code accepted — and fails below 17 m. That is a
measurement of the world that was built, not of the intention: the previous code passed its
own 15 m check while standing on the road, which is why the check is now against the
footprint.

It also builds the victory and the defeat results page and asserts that each leaves two
buttons and a startable race behind it.

Not covered: anything about how it looks. Trees, markings and the sheen on a card are
judged by eye, and the only eye available is the player's.
## Version 1.14
No new test: the barrier is counted by the existing budget check (draw items, meshes,
materials) and its placement shares the road-distance rules already asserted for the city.
