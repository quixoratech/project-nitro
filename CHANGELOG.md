# Changelog

## 1.14

**A barrier along the road.** The ring road had a kerb and a painted line and nothing
along its edge, which is most of why it reads as a strip of asphalt lying in a field rather
than a road. There is now a guard rail on both sides — a post every segment and a rail
between them, two instanced meshes for two draw calls — and it stops at the mouth of each
link road, because a rail across a junction is a wall in the road. It casts a shadow,
because a barrier without one looks painted on.

## 1.13

**The city was standing on the road.** The placement code compared a building's *centre*
with the road's centreline and accepted anything fifteen metres away. A thirty-metre tower
fifteen metres from the centreline has a third of itself over the racing line, which is
what the screenshots show: a street of towers growing out of the tarmac. Clearance is now
half the footprint, measured to the road, plus the road itself plus a footway — and the
closest building the placement actually produced is asserted by a test (`tests/world_rules.gd`),
so it cannot silently come back.

**Shortcut link roads are roads now.** They were one flat quad lying on the terrain: a dark
smear with a hard edge, floating where the ground fell away. They are laid out like the
ring road — asphalt that follows the ground under it, a white edge line down each side and
a dashed centre.

**Trees are trees.** The pine was four cones with the top one painted white, which reads
as a placeholder — a white triangle on a stick. It is now a trunk you can see and six
skirts that darken towards the ground and lighten at the tip. The broadleaf has a proper
crown, and there is a fourth kind of thing in the scatter — low shrubs — so the verge has
three depths instead of one repeated silhouette. One extra MultiMesh, one extra draw call.

**The end of a race is a page, not a menu.** Crossing the line used to open the main menu
with a sentence in front of it. There is now a results card over the track: victory or
defeat, your position out of the field, the time, your best, the credits — the card grows
from 82% with an overshoot, slides up, and a win throws twenty-two tweened squares of clay.
A loss shakes once and stays still. Two buttons: race again, or the menu.

**More clay.** Every panel and button now has a light rim all the way round over a deeper
shadow, and every card has a broad sheen across its top third. It is two style-box
properties and one extra rounded rect per card, and it is the difference between a rounded
rectangle and a soft lump of clay under a lamp.

**For the phone that reported 13 fps.** The rescue floor triggered below 12 fps, which a
device sitting at 13 or 14 never reached — it existed for exactly that device and could not
see it. It triggers below 18 now, and a preset change resets the governor's ration of
render-scale moves, so a device that spends its ten changes at Ultra still has moves left
at High. A 2 GB device also skips FXAA (a full-screen pass on top of a render scale that is
already soft) and builds the lite world at every preset. Nothing was taken away: the pixel
budget and the resolution ladder still do the work, and every effect is still on.

## 1.12

**Race start was the most expensive frame in the game, and it was also the frame that
crashed.** Everything the previous two releases fixed was about the race running; this is
about the moment it begins.

**The reflection probe baked inside the race-start frame.** A `ReflectionProbe` with
`UPDATE_ONCE` renders a cubemap of the whole valley — six faces, in one frame — and it was
created and baked in the same frame as four cars, the HUD, eight touch pads and
`apply_quality()`. It is now created disabled, unbaked, and baked half a second into the
countdown when a frame costs nothing. On a phone it is not created at all until the device
has proved it can hold 55 fps.

**`apply_quality()` no longer reallocates what it is not changing.** It is called at race
start as well as from Settings, and each call used to rewrite `scaling_3d_scale` (a 3D
framebuffer reallocation) and the directional shadow atlas (a new 16–67 MB texture), even
when the values were identical. Both are now written only when they differ.

**A crash inside a race now names its step.** `mark()` refreshes `user://diag.txt` as well
as the stage file, and race start is marked in four steps — `race: cars`, `race: effects`,
`race: hud`, `race: pads`. If the process dies at race start, the next launch's recovery
screen shows which of the four it was, on which GPU, at which renderer, with a button that
copies the whole report.

## 1.11

**A crash is a bug, and Ultra is the player's choice.**

**Render-scale changes are rationed.** Moving `scaling_3d_scale` reallocates the 3D
framebuffer, and on a section of mobile drivers that reallocation is the one operation
that can take the process down. 1.10's governor could move it every second or so, in
both directions, for a whole race — a crash timer, not a governor. It now moves at most
once every 2.5 seconds, at most ten times a race, and it remembers the scale that just
failed (`fail_scale`) so it cannot climb back into it and breathe in and out forever.
A new race starts with a fresh budget.

**The preset is the player's decision.** Choosing Ultra and being handed High three
seconds later is what "Ultra does not work on my phone" actually means. Resolution now
absorbs a slow device first; the preset only steps down once the render scale is already
at its floor (0.36) and the game is still under 24 fps. It steps back up only when the
device is at the top of its budget and comfortably above 57 fps.

**Shadows are not switched off to buy frames.** The governor used to disable the sun and
hide the grass at a low scale. It now shortens the shadow distance to 55 m instead, so the
car still casts one, and it gives the distance back when the resolution recovers.

**A software renderer is detected at boot.** SwiftShader and llvmpipe are what an Android
build falls back to when it cannot get a GLES context; every frame of the real game will
be single digits. That device now starts in safe mode instead of spending twenty seconds
finding out.

**When it does go wrong, there is something to send.** `device_report()` — version,
device model, cores, RAM, GPU name and vendor and API, renderer, `mobile`/`weak`/`safe`,
screen and window size, render scale, preset, whether bloom was proven or failed, and the
last build stage — is written to `user://diag.txt` before the world is built. The
crash-recovery screen shows it with a "Copy this report" button, and Settings has the same
screen under "This device". A phone has no log file; this is the sentence to send instead
of "it crashed".

## 1.10

**The frame rate collapse.** A 12 GB Snapdragon reported one to four frames a second at
Ultra, which is not a slow device — that is something drawing the world more than once.
It was. In 1.9 the water-reflection viewport stopped being told to switch itself off
every frame ("only touch it when the state changes"), and a `SubViewport` in the tree
with nothing telling it otherwise starts in *update when visible*: the entire scene was
being rendered a second time, every frame, on every device, for a reflection phones are
not allowed to have anyway. It is now disabled at birth. On top of that, 1.9 had turned
on three other things that were never measured on a phone: anisotropic filtering on six
samplers (up to sixteen texel taps each), SOFT_HIGH shadow filtering (25 taps per
shadowed pixel), and native resolution at Ultra — on a 1440p panel that is 4.6 million
pixels of 3D. All three are reverted or gated.

**A phone is capped by pixels, not by ratio.** 0.9 of a 1440p screen is still four
megapixels; 0.9 of a 720p screen is less than one. The 3D buffer now has a pixel budget
per preset (0.85 / 1.05 / 1.3 / 1.55 MP, three quarters of that on a low-memory device)
and the render scale is whatever fits inside it. A 1440p phone stops paying four times
for pixels it cannot show; a 720p phone still gets all of its own.

**A rescue floor for devices that are failing, not just slow.** The adaptive ladder walked
down one step a second, which assumes a device is a bit slow. At four frames a second it
is not a bit slow: it is pathological — a driver on a software path, a shader a GPU
hates, a thermal hole, a panel four times the size the preset was written for. If the
frame rate stays under 12 for a second and a half, the game drops straight to the
bottom: half resolution, no shadows, no bloom, no grading, no MSAA/FXAA, a 150 m draw
distance. It lets go only after eight seconds at 50 fps or better. `tests/rescue.gd`
proves it with a stubbed frame rate, because a CI runner cannot really run at four
frames a second.

**Quality is earned.** Bloom and colour grading come with Ultra on a desktop; on a phone
they switch on only after ten seconds at 55 fps or better, and if the device collapses
afterwards they stay off for the rest of the session instead of being retried every
minute. A phone that can hold Ultra gets all of it; a phone that cannot never sees it.

**The frame rate cap is 60 everywhere.** It used to be 30 at the bottom preset on a
phone: a device perfectly capable of 60 was being held at 30, which reads as lag.

## 1.9

**Installing.** The build publishes two files: `ProjectNitro.apk` signed v1+v2+v3, and
`ProjectNitro-v1v2.apk`, the same app with the same signing key signed with the older two
schemes only, for an installer that rejects the first one. The build now also proves the
things a phone checks and a desktop tool can miss: exactly one JAR signature in the
archive (two of them is the classic cause of `INSTALL_PARSE_FAILED_NO_CERTIFICATES`), a
zip that is not truncated, and an independent `jarsigner` verification. The release notes
carry the exact byte count and SHA-256 of each file, so a damaged download can be spotted
before it reaches the installer.

**Ultra is Ultra on a phone.** The resolution cap on a phone used to be one flat 0.9 —
0.78 on a low-memory device — whatever preset was chosen, so a 2 GB phone could pick
Ultra and still render at 78% of its screen for ever. The cap now follows the preset
(0.68 / 0.8 / 0.88 / 0.95 on a low-memory device, up to native on a roomy one), and the
dynamic governor still gives resolution back only up to that ceiling and takes it away
when the frame rate falls. Bloom and colour grading, which were switched off on every
phone, are back at Ultra: an Ultra without them was a High with a different label.

**Better ground.** Anisotropic sampling on the terrain and the road, which is where a
racing camera actually looks (grazing angles a few metres ahead of the wheels). Ultra
adds 50% more terrain triangles (22 cells across a chunk instead of 18) and a denser far
mesh, so a hillside at 200 m is a hillside and not four-metre blocks.

**Fewer trips to the same place.** Each car asked the terrain function for the ground
under it twice per frame (shadow and out-of-the-world net); it asks once. The checkpoint
pillar is re-derived at 10 Hz instead of 60, the camera stops drawing random numbers when
it is not shaking, and the race position is computed once per frame instead of once per
car.

## 1.8

An optimisation release: the same world, the same effects, less work per frame and
much less memory. Nothing was removed to get it.

**The HUD and the minimap were rebuilt 60 times a second.** Four Label rebuilds, a
speedometer, a nitro bar and a minimap whose entire outline — 134 points of
trigonometry — was regenerated from the terrain function on every physics tick. They
now run at 20 Hz, and the minimap's outline is built once per map; only the markers
move. Digit reads are unaffected: the strings only change when the numbers do.

**The shadow atlas is quarter size on a phone.** Godot's default directional shadow
atlas is 4096 x 4096 — a 67 MB texture, the largest single allocation in the game, on a
device with 2 GB of memory in total. Phones at the two low presets now get 2048 and
1024; a phone that can hold the top presets keeps the full atlas.

**Four cars were four copies of the same materials and meshes.** Every car built its
own paint material, headlamp material, beam material, beam cone, tyre, rim, glow sprite
and contact shadow, and rebuilt them every race. They are the same pixels on all four
cars, so they are now built once and shared.

**The scenery, the flags and the road furniture are instanced.** Twenty-five blocks
were twenty-five cube uploads, twenty-five materials and twenty-five draw calls; eight
poles and eight flags were sixteen separate meshes. Both are now a handful of instanced
draws of a shared mesh.

**Per-frame work that did nothing.** The wet-road material was re-swapped and three of
its uniforms re-set on every frame; the motion blur pushed an unchanged uniform on every
frame; the four cars re-derived the position of the pond with trigonometry on every
frame; and the water mirror was poked even when it was switched off. All four now happen
only when something actually changes.

## 1.7

The build where the ground is there and the phone gets to keep its frame rate.

**Falling out of the world.** Terrain collision was only built for chunks within 95 m
of the ring road, which left the entire middle of the map — where both cross-country
roads and the sky bridge run — with nothing to stand on. Driving onto that road drove
you straight through the ground. Every chunk has collision now, and there is a second
net behind it: a car more than six metres below the ground is put back on the road,
whatever caused it.

**Rocks.** They were two noise-pushed seven-sided spheres in one brown, with one huge
bump of normal map across each. They are now twelve-sided, displaced by a broad shape
noise plus a tight chipping noise, shaded per facet, with moss on the faces that point
at the sky, a tighter stone normal map, per-instance rotation and scale — and they sit
between 19 and 46 m from the road instead of 14, because a boulder six metres off the
tarmac is a thing you hit in the dark.

**"Ultra does not run on my phone."** The preset was decided once, four seconds into a
race, and never looked again. It now adapts for the whole race: three-second windows,
down a step below 24 fps, up a step above 55, and it can never climb past the preset
chosen in Settings. On top of that, a phone no longer gets the expensive half of any
preset: two shadow cascades at every preset (four on desktop), 3D capped at 0.9 of the
screen (0.78 on a low-memory device), draw distance capped at 380 m, and **the water's
mirrored camera is desktop only** — it was a second full render of the scene, and it is
what made the pond areas drop to single-digit frames.

**Also fixed**
- The tunnel is two draw calls instead of fifty-six.
- Terrain off the road no longer casts shadows, and neither do trees, buildings or the
  skyline: all of it was outside the shadow distance anyway.

## 1.6

The build where the boost and the back button work.

**Nitro, properly this time.** The boost only ever multiplied `engine_force`, and the
car is a `VehicleBody3D`: asking for twice the torque mostly spins the wheels, so the
tyres were free to refuse the whole thing and refusing it looks exactly like a dead
button. Nitro now applies its push straight to the body (15 m/s² for as long as it is
held, up to 1.35× top speed), still doubles the engine force, only drains while it is
actually pushing, and `tests/nitro.gd` drives the real car with the throttle off and
insists the bottle moves it on its own.

**The ignition is gone.** "Press START or nothing happens" was a deadlock in three
releases, it hid the throttle behind a button, and nitro could not fire while the engine
was off — which is the *other* reason nitro looked broken. The engine now runs from the
start of the race, the countdown runs itself, and the button, the label and the
"ENGINE OFF" text are all removed.

**A settings screen you can leave.** "Back" used to sit in the header grid with the clay
card starting thirteen pixels below it, so the card covered it. There is now one corner
Back button, added last, on top of everything, positioned from the viewport — and the
Android back gesture and Escape work too, from any sub-screen or from a race. Tapping a
row also no longer rebuilds the whole page (that flash looked like the game
interrupting); it updates the one word that changed.

**Safe mode, again.** The flag still cleared itself on reaching the menu, but the
*quality preset* on an existing save was still the old build's, so the world stayed
lite. Saving a version number now re-decides it once on upgrade. The menu prints the
version, so "which build am I actually running" is answerable from the game.

**Graphics, including on the cheap preset**
- A fake contact shadow under every car: one soft dark blob on the ground, on at every
  preset. Nothing else sits a car on the road like this does, and it matters most at the
  bottom preset, where the sun casts no shadows at all.
- Terrain detail and sky clouds are on at *every* preset, not just the top two: one
  extra texture sample each, and without them the world is a painted carpet.
- The tunnel is now two draw calls instead of fifty-six (42 rock blocks and 14 lamps
  merged into two meshes; one collision box per block as before).
- The bridge, the road lighting and the barrier skirts from 1.5 stay.

**Optimisation, more of it**
- Terrain chunks more than 70 m from the road no longer cast shadows, and the far LOD
  copy never does: that is a second draw of the same geometry per cascade.
- Trees, city blocks and the skyline are out of the shadow map (they are all beyond its
  distance on a phone anyway).
- The lite world skips the far LOD mesh entirely: half the terrain objects and half the
  terrain memory, in exchange for full detail at distance.
- Every pad and corner button is clamped into the visible rect after it is positioned,
  so no arithmetic error can ever put a control off-screen again.

## 1.5

The build where the screen stops lying about what the game is.

**Safe mode was a trap.** It was sticky: once a launch ended in it, `user://safe.txt`
stayed `"1"` for ever, and safe mode is a flat background colour, a lite world, no rain,
no beams, no fog and `q = 0`. That is why the game looked like a pink void with a
washed-out green hillside no matter what was selected in Settings. Reaching the menu now
clears the flag, so the next launch is normal — and if that launch is the one that
fails, the boot screen offers safe mode again. The Settings button clears it and
rebuilds the scene in place instead of asking for a restart. Safe mode also keeps its
sky and its terrain shader: it is a smaller world with the effects off, not a different
game.

**Every phone was treated as a weak phone.** `weak` was `OS.has_feature("mobile")`, so
the world was always lite on a phone — two thirds of the trees, half the grass, less
than half the lamps, no city past sixty metres — and no setting could undo it. It is now
RAM and core count, and world density follows the quality preset instead.

**The HUD had two layouts fighting over one screen.** The corner buttons were plain
`Button`s with only an icon, and a `Button` sizes itself to its icon's native pixels:
192-pixel art meant 200-pixel buttons laid out at hard-coded positions, whatever size
they were asked for. Those were the grey rectangles floating over the track, the button
that hung off the right edge, and the nitro bolt you could not reach. They are
`TextureButton`s now, sized exactly, and every position is measured from a corner of the
actual viewport with a margin, so a 20:9 phone and a 4:3 tablet both get the same
layout. `tests/hud.gd` checks that every control is on screen and every pad has a real
action.

**The reset button did nothing at all.** It was drawn, it was wired to the `reset`
action, and nothing ever read the action. It is now a recover: back onto the road at the
current progress, upright, stopped.

**Nitro.** It drained while the engine was off or at terminal speed, where it did
nothing, and it drained fast: three seconds of push and sixteen to refill. It now only
empties while it is actually pushing, gives 2× the engine force instead of 1.8×, and the
button dims as the bottle empties so "nothing happened" is visible instead of mysterious.

**The bridge.** The deck was 12 m wide with its parapets at ±6 m inside a 7.6 m road:
the car hit the side of its own bridge, the rails stuck out past the deck at both ends,
and the sloping ends of the strip had nothing under them. The deck is 17 m wide, runs
the full span, the parapets stand outside the lane with a glowing lip, piers are built
only where the deck is actually above the ground, and every parapet segment near the
ring road is left out, because a rail across a junction is a wall in the middle of the
road.

**The edge barrier** follows the higher of its two ends and has a buried skirt, so it
neither floats over a crest nor disappears into a hollow. The ground under the road no
longer gets a sixteen-metre black band painted across the terrain.

**Claymorphism.** Settings, and every menu behind it, is now clay: one fat pastel body
per control, a soft shadow under it, a light inner edge top-left and a darker one
bottom-right, and a press that sinks the lump instead of changing its colour. `clay.gd`
holds the whole material. The section titles are clay chips and the settings live on a
scrolling clay card.

**Quality up, not just down.** Phones start at Medium and capable ones at High instead
of at the bottom of the ladder, 3D render scale is 0.68/0.8/0.92/1.0 instead of
0.55/0.72/0.88/1.0, the terrain keeps a detail layer even on Low, and the sky keeps its
clouds on every preset. The dynamic-resolution governor and the four-second preset tuner
still have the last word.

**Long frames, again.** The world yields one terrain chunk per frame instead of every
eight, and the road, decor and scenery setup are coroutines that yield between groups.
A second of main-thread work in one frame is an ANR; a hundred ordinary frames are not.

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
