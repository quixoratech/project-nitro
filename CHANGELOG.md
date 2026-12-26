# Changelog

The phase history that used to sit in the README. Newest work first is not the order
here: the phases are kept as they were written so earlier reports still line up.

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
