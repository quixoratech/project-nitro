# Changelog

## 1.4

The build that actually starts.

**The "IGNITION" freeze.** The starter ran inside `Car._physics_process` after the
`freeze` return, and the start line holds the car frozen until the engine catches. So
the starter never turned, the engine never caught, the countdown never resumed, and
the game sat on the word IGNITION for ever — which on a phone reads as a crash. The
ignition runs before the freeze check, two safety nets finish a crank that lasts a
second or switch the engine on after six, and `tests/ignition.gd` is the regression
test.

**More bugs found and fixed in the same pass**

- The pond and the fountains were on render layer 2, which the main camera stopped
  seeing when the road moved to layer 3 to fix the mirror feedback loop. Invisible
  water, for two releases.
- On-screen pads scaled the node and the touch shape by the same factor, so the hit
  areas were a fraction of the visible buttons.
- `Basis` has no `scaled_local` here, which had taken the whole script graph down in
  the previous attempt; the barrier segment now stretches with a basis column.
- The barrier's reflective band was never stretched either, so it was one short block
  every nineteen metres instead of a stripe.
- Grass skipped a whole quadrant of every map without a city, and the grass on/off
  switch was applied before the grass existed.
- The minimap indexed `targets[leg]` without checking that targets existed.
- `cam.look_at()` with a rolled car is a degenerate call and was guarded.
- The boot scene forwarded to the game in the same frame that created it, which the
  engine drops.

**No splash.** The Godot boot logo is off and the recovery screen only appears after a
launch that did not finish. A clean start goes straight into the game.

**A HUD made of icons.** Gas, brake, steer, nitro, drift, camera, reset, pause and the
ignition are PNG buttons drawn by `tools/make_icons.py`, with a big speed readout, a
gear chip and a styled nitro bar.

**Phones first.** Low renders 3D at 55% and draws 180 m, with the terrain's second
detail layer, the sky's second cloud layer, headlight beams and grass switched off.
Dynamic resolution now hands resolution back when there is headroom instead of only
ever dropping it. The world yields between scatter, city, tunnel, street, grass and
border instead of building them in one frame.

**More 3D.** Lamp posts down both sides with heads that follow the time of day,
chevron boards on the eight tightest corners, a fogged distant skyline, brake discs
and calipers in every wheel, livery stripes on the racing cars, and three more paint
colours.

## 1.3

Signing, maps, cameras and a driving model.

**Installable again.** Every build before this one was signed with a throwaway key, so
each new APK was a different identity from the one already installed and Android
refused it — several OEM installers report that as `INSTALL_PARSE_FAILED_NO_CERTIFICATES`
or "invalid APK signature". The workflow now signs with one committed development
identity (`signing/nitro-dev.p12`), asserts v1 and v2 after signing, and downloads the
published asset back to check its checksum and its signatures. Uninstall once to leave
the throwaway-signed build behind; updates install over each other from here.

**Four maps.** The ring is now a radius plus two harmonics, chosen per map, so the
corners and the lap differ: Neon City, Sunset Coast, Alpine Pass and Desert Canyon, each
with its own terrain height, grip, ground colours, scatter density, city or no city, and
mist in the fog.

**An edge to the map.** Jersey barriers follow the road all the way round, one instanced
mesh plus one static box per segment, with an alternating reflective band, a physics
clamp behind it, and the boundary drawn on the minimap.

**Driving.** The engine has to be started (button, key E, the throttle, or eight
seconds of nobody touching it), the start lights hold until it catches, steering is
speed-sensitive and self-centres, a small slide correction helps a thumb on a button,
brakes bite harder, and lifting off scrubs speed.

**Cameras.** Chase, Close, Hood, Bumper and Cinematic, saved with the profile and
switchable during a race.

**Realism.** Buildings gained glazed shopfronts, canopies, pilasters, sign bands,
balconies, parapets, plant rooms, water tanks and air-conditioning banks; the facade
shader gained a retail ground floor, slab bands, grime under the sills and a stone
plinth; the ground shader layers grit, patches and hillside colour and puts banded rock
on slopes; the road gained kerbs, a raised footway and lane dividers.

The phase history that used to sit in the README. Newest work first is not the order
here: the phases are kept as they were written so earlier reports still line up.

## Unreleased

### Added
- Clear-coat style paint: a metallic base plus a Fresnel lacquer lobe, with a flake
  sparkle faded by screen-space derivatives so it cannot alias. True `CLEARCOAT` is a
  Forward+ built-in, so this is the Compatibility equivalent.
- Wet asphalt: puddle mask, gloss and a normal map inside the puddles, and a planar
  reflection from a quarter-resolution mirrored camera on High and Ultra, refreshed
  every other frame.
- Neon signage on two thirds of the city blocks, in one instanced MultiMesh, which is
  what the bloom pass has to work with.
- Headlight beams: two additive cones per car, fading along their length and by how
  edge-on they are, switched on when it is dark or the weather is thick.
- Speed-based radial motion blur on a canvas layer under the HUD, driven by speed with
  a push from nitro, skipped below 50 km/h and under 2% strength.
- `render check` workflow: runs the real project on a software GPU under Xvfb, drives
  a night race in the rain, fails on shader errors and uploads screenshots.
- Settings screen with sections and arrow rows, the way a racing game lays it out:
  quality preset, anti-aliasing, FPS counter, camera, weather, time of day, rivals,
  steering and volume sliders. Options save and rebuild in place.
- Four graphics presets (Low, Medium, High, Ultra) that drive render scale, FPS cap,
  MSAA/FXAA, shadow cascades and distance, bloom, colour grading, grass, water
  reflection, rain density, draw distance and a reflection probe on the player.
- Dynamic resolution on every preset: if frames stay under 26, the 3D scale drops
  instead of the detail.
- City blocks: seven building silhouettes with set-back tiers, cornices, roof plant
  and masts, instanced on both sides of the ring road in the neon quarter, with
  collision. Windows light up after dark.
- Brake lamps that come on when slowing.

### Changed
- The car shell is two vertex-coloured meshes plus one per lamp pair instead of about
  forty nodes with a material each, and the body has nine stations, an inset
  greenhouse, wheel arches, mirrors, a wing, roof rails, a grille, a skid plate and an
  exhaust.
- Phones default to the Medium preset; the start grid is two rows of two and the AI
  rolls off the line over 1.5 s instead of shoving the leader.
- `tests/run_all.sh` reports a passing script that still logged `ERROR:` lines as a
  check warning.

- `android apk` workflow: every push builds a signed APK and, on `main` and `v*` tags,
  attaches it to the rolling `latest-build` release, so a phone can install the game
  without a build machine. Signing uses a throwaway key unless
  `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_USER` / `ANDROID_KEYSTORE_PASSWORD` are
  set.
- `tests.yml` parses every tracked script with `--check-only` before running the suite.
  `tests/run_all.sh` re-emits a failing script's `FAIL` / `SCRIPT ERROR` lines as a check
  annotation instead of leaving them buried in the log.

### Fixed
- The APK installed nowhere: it carried a v3-only signature, which Android 8 and older
  cannot read, so the phone answered `INSTALL_PARSE_FAILED_NO_CERTIFICATES`. The build
  now signs with v1, v2 and v3 and fails if the schemes are missing.
- A car wedged on a slope with the throttle held never counted as stuck, so it sat at
  0 km/h with no way back to the road.
- `tests/drive.gd` did not compile (`Cannot infer the type of "health"`): the health
  readout copied a dynamic `m.player.health` into a `:=` binding.
- `tests/selftest.gd` no longer asserts that the car is upright after an unsteered
  three-second throttle burst, which depended on where the scenery happened to be.


## Phase 1 — first playable core

Touch buttons; keyboard: arrows, Shift nitro, Space drift, R reset. Win credits to buy
the Rally and Sports cars. Android APK (**untested**): install export templates, then
Project > Export > Android.

Graphics: Low is 60% render scale with a 30 FPS cap, Medium 80% / 45 FPS, High 100% /
60 FPS with shadows and glow. Low is picked automatically under 5 GB of RAM.

## Phase 2

Circuit, time trial, drift and exploration (20 orbs) modes; rain and fog; water
crossing; road markings; paint and three upgrades per car; synthesized sound and music
with volume sliders; minimap; collision sparks and camera shake.

## Phase 3

The phone closure seen in Phase 2 was not reproduced, so its cause is still unknown.
`tests/stress.gd` runs all modes, presets, weathers, garage, water, impacts and safe mode
headless. Terrain detail was reduced from 16 to 12 cells per chunk.

## Phase 4

Day, sunset and night with headlights; three rival levels with lanes, avoidance and
nitro on Hard; checkpoint rush mode; start gantry, two jump ramps, desert ruins, radio
mast and windmill. Automatic safe mode removed.

## Phase 5

Two cross-country roads with a bridge and a cave, four landmarks to discover in
Exploration (200 credits each), and a world map with region starts.

## Phase 6

Distant terrain uses a low-detail mesh; Low lowers resolution further if FPS stays under
25; FPS readout; countdown with beeps; clearer results.

## Phase 7

Driver profile with stats and 8 achievements; car damage (below 40% the car smokes and
loses power; a new race repairs it); steering sensitivity.

## Phase 8

Off-road challenge (10 flags off the road, 75 s, 300 credits) and Delivery run (4
landmarks in order, 450 credits).

## Phase 10

Time trial shows a ghost of your best run. The race pauses if the app loses focus; tap
Pause to resume.

## Version 1.2 — graphics pass

Procedural noise terrain; normal maps (ground, road, rocks); roughness variation (paint,
rust); ambient occlusion baked into vertex colours plus a contact shadow (SSAO is not
available in the Compatibility renderer); sun shadows (Medium, High); backlit flags;
mirrored-camera water reflection (High); water caustics; rim light on paint; height fog
(volumetric fog is not available); glow (Medium, High); ACES tone mapping.

## Still open from the original spec

Missions beyond landmark discovery, streamed map loading, object pooling beyond the
fixed particle emitters, reflections beyond the water mirror, cave/canyon interiors
beyond the single tunnel, cinematic menu scenes, and obstacle avoidance beyond other
cars. `DEPENDENCIES.md` records the plugins that were considered and skipped.
