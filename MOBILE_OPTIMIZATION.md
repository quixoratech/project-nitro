Compatibility renderer (no Vulkan path). Terrain split into 48 m chunks with two detail
levels, dithered across a 14 m overlap so the swap is not a pop; all chunks are
preloaded because the map is small. Scenery uses 4 MultiMeshes. CPU particles, no
textures on geometry except procedural noise, and no dynamic lights besides the sun.
Shadows only on Medium and High. Camera distance, fog, render scale and the FPS cap
change per preset.

## Presets

| | Render scale | FPS cap | Shadows | AA | Glow | Fog | Camera far |
|---|---|---|---|---|---|---|---|
| Low | 60% | 30 | off | off | off | 0.007 | 220 |
| Medium | 75% | 45 | 2 cascades, 65 m | FXAA | off | 0.0045 | 320 |
| High | 90% | 60 | 4 cascades, 100 m | MSAA 2x | yes | 0.003 | 460 |
| Ultra | 100% | 60 | 4 cascades, 150 m | MSAA 4x | soft-light | 0.0022 | 620 |

Anti-aliasing can be overridden on its own from the settings screen (`Auto`, `Off`,
`FXAA`, `MSAA 2x`, `MSAA 4x`); `Auto` follows the preset.

A phone defaults to Medium. Every preset lowers the 3D render scale by 4% at a time
(down to 50%) if the frame rate stays under 26 for three seconds, because losing
resolution is far less visible than losing detail. Safe mode forces Low and turns off
sound, decorations, weather and shader normals.

Draw calls: the car shell is two meshes plus one per lamp pair, and each wheel is a
tyre and a rim, so a four-car grid is about 60 nodes instead of the 180 it used to be.
The city is seven MultiMeshes of instanced silhouettes with one shared facade material
whose `night` uniform follows the time of day. Water is the only second camera, and
only on High and above; a reflection probe follows the player on the same presets.

## Still missing

Streamed chunk loading, occlusion culling, mesh LOD beyond the near/far terrain split,
and object pooling beyond the fixed particle emitters. Reflections are a second camera
mirroring into the water only, and only on High.

## What the bottom preset actually turns off (1.4)

| Feature | Low | Medium | High | Ultra |
| --- | --- | --- | --- | --- |
| 3D render scale | 0.68 (drops to 0.42, recovers to 0.68) | 0.8 | 0.92 | 1.0 |
| Draw distance | 180 m | 300 m | 460 m | 620 m |
| Shadows | off | 2 splits, 65 m | 4 splits, 100 m | 4 splits, 150 m |
| Terrain second detail layer | half | on | on | on |
| Sky second cloud layer + halo | half | on | on | on |
| Headlight beams | off | on | on | on |
| Grass | off | on | on | on |
| World density (trees, lamps, city radius, collision radius) | lite | lite | full | full |
| Reflection probe | off | off | on | on |
| Road mirror (wet) | off | off | on (non-mobile) | on |
| Motion blur | off | on | on | on |
| Bloom | off | off | on | on |

The frame-rate governor starts at whichever preset was saved, drops the 3D scale by
0.05 after three seconds under 26 fps, and gives it back after two and a half seconds
above 48. Since 1.7 it can also change the preset, and it keeps doing it for the whole
session (see below).

## 1.5: what actually changed about the cost

**The world is built one chunk per frame.** It used to yield every eight chunks, and a
chunk is a 12×12 terrain grid plus a far copy plus a concave collision body. Eight of
those in one frame is a second of main-thread work on a phone, and a second of
main-thread work is what Android answers with "System UI isn't responding" — the phone
looked like it had switched itself off. One chunk per frame costs a few more frames of
loading and removes the long frame entirely.

**The road and the decor are built across frames too.** Eleven ribbons of 360 quads,
then the water, flags and fountains: `extras.setup()`, `decor.setup()` and the scenery
between them are now coroutines that yield between groups.

**A phone is no longer assumed to be weak.** `weak` used to be "is the platform
mobile", so every phone got half the trees, two thirds of the grass, a third of the
lamps and no city past sixty metres, and no setting could undo it. It is now measured
from physical RAM and core count (< 3.5 GB or < 4 cores).

**World density follows the preset, not the hardware.** Low and Medium build the lite
world; High and Ultra build all of it. That makes the top of the quality ladder mean
something on a device that can afford it, and it keeps a cheap phone on the tight
build.

**Safe mode is a recovery, not a setting.** Reaching the menu clears the flag, so the
next launch is a normal one; if that launch is the one that fails, the boot screen
offers safe mode again. Turning it off from Settings rebuilds the scene immediately
instead of asking for a restart. Safe mode also keeps the sky and the terrain shader
now — it turns off effects, it is not a pink void.

**Measured nowhere.** There is no phone in this build environment, so none of the
above is a frame-time claim: it is a description of what the code does. The only
numbers in this game come from the FPS counter on the device it is running on.

## 1.7: the preset follows the phone

**The preset is no longer decided once.** It used to be tuned four seconds into the
first race and then saved, which meant a phone that was fine for four seconds and then
cooked was stuck on that preset for the rest of its life, and a phone that started slow
never got its quality back. The tuner now runs for the whole session in three-second
windows: below 24 fps it steps the preset down, above 55 fps it steps back up, and it
may never climb above the preset chosen in Settings — that choice is a ceiling, and it
is saved as `ceiling` so the game remembers it. A player who picks Ultra gets Ultra
until the phone proves it cannot, and then gets a playable game instead.

**A phone no longer gets the expensive half of any preset.** Four things are now
mobile-only caps applied inside every preset rather than features of the top two:

| | Desktop Low..Ultra | Phone Low..Ultra |
| --- | --- | --- |
| 3D render scale | 0.68 / 0.8 / 0.92 / 1.0 | same, capped at 0.9 (0.78 on a low-memory device) |
| Draw distance | 180 / 300 / 460 / 620 m | 180 / 260 / 340 / 380 m |
| Directional shadows | off / 2 / 4 / 4 cascades | off / 2 / 2 / 2 cascades, 40-90 m |
| Water mirror camera | High and Ultra | never |

The cap is applied before the dynamic scaler reads its ceiling, so the scaler cannot
climb back to the value the preset asked for. The mirrored water camera was the single
biggest fixed cost in the game: a second render of the same scene at the same settings,
for a reflection nobody can see at speed. The pond areas are where the report's frame
rate collapsed.

**Every chunk has collision.** Collision used to be built only for chunks within 95 m of
the road, on the reasoning that nothing drives anywhere else. Both cross-country roads
run through the middle of the map, so the car drove off the end of the collision and
fell out of the world. Every chunk now gets a concave body — a few kilobytes and a
millisecond each, at load — and there is a second net: a car more than six metres below
the terrain is put back on the road.

**Nothing here is measured.** There is no phone in this build environment. The table
above describes what the code does, not what a device achieves; the only frame rate that
means anything is the one on the phone in your hand, in the corner of the screen.

## 1.8: the same world, less of it paid for twice

Nothing in this section removes a feature. It removes work: duplicate resources, work
repeated on a timer that nothing needed, and one very large texture.

**Measured, not claimed.** `tests/budget.gd` walks the live scene and prints what the
game costs; the CI job publishes it as a build notice. Same instrument, same runner,
1.7 against 1.8:

| | 1.7 | 1.8 |
| --- | --- | --- |
| Draw items in the tree | 507 | 382 |
| Distinct meshes | 466 | 329 |
| Distinct materials | 223 | 59 |
| Scene nodes | 1415 | 1219 |
| Physics bodies | 210 | 139 |
| Collision shapes | 598 | 598 |
| Instanced objects (unchanged look) | 3082 | 3114 |
| Script time per physics frame | 1.01 ms | 0.87 ms |

Draw items are what the renderer has to submit once per pass, so 507 -> 382 is a quarter
of the submission cost, and 223 -> 59 materials is most of the state changes between
draws. Both are paid twice on any preset with shadows, because the shadow pass draws the
same geometry again.

**The shadow atlas was 67 MB.** Godot's directional shadow atlas defaults to
4096 x 4096, four bytes a pixel, which is the largest single allocation this game makes
and more memory than everything else in it put together. It is now 2048 on a phone at
Medium (16.8 MB), 1024 at Low (4.2 MB) and the full 4096 only at High and Ultra, which
are the presets a device with memory to spare has to hold anyway. A quarter of the
linear resolution is a slightly softer penumbra on a six-inch screen; it is not a
missing effect. This number is arithmetic, not a measurement: the headless harness runs
the desktop path, so the saving does not show in the table above.

**What was duplicated.**
- Four cars each built their own paint material, headlamp material, beam cone, tyre,
  rim, glow sprite and contact shadow, and rebuilt all of it every race. Those are the
  same pixels on all four cars: now built once for the class.
- Twenty-five scenery blocks were twenty-five cube uploads, twenty-five materials and
  twenty-five physics bodies. Now one cube, one material per colour, one body, and one
  instanced draw per material.
- Eight flag poles and eight flags were sixteen meshes. Now two instanced draws.
- One material per colour for road markings and particles instead of one per call.

**What was repeated.** The HUD and the minimap rebuilt on every physics tick (four
Label re-shapes, a speedometer, a nitro bar, and a minimap outline regenerated from the
terrain function: 134 points of trigonometry). They now run at 20 Hz and the minimap
outline is cached per map. The wet-road material was re-swapped and its uniforms re-set
every frame, the motion blur pushed an unchanged uniform every frame, the pond position
was recomputed four times a frame, and the water mirror was poked even while off. All
four now happen when something changes.

**Still not a frame rate.** No phone was involved. The numbers above are object counts
and engine-reported script time from a headless CI runner, and they say what the game
asks the device to do, not what the device achieves. The only frame rate that means
anything is the one in the corner of the screen on the phone in your hand.

## 1.10: why a flagship was slower than a phone

The report that produced this release was one to four frames a second on a 12 GB
Snapdragon at Ultra. That is not a device running out of power; that is a device being
asked to do something twice. Four things were wrong, and only one of them was new that
week.

| What | Why it cost | Now |
| --- | --- | --- |
| The water reflection `SubViewport` | Left in *update when visible* — a whole extra scene render per frame, on every device | Disabled at creation; enabled only on desktop at High/Ultra |
| Anisotropic sampling on 6 samplers | Up to 16 texel taps per texture per pixel, at native resolution | Plain trilinear |
| SOFT_HIGH shadow filter | 25 taps per shadowed pixel | Godot's default (SOFT_MEDIUM) |
| Native resolution at Ultra | 1440p is 4.6 megapixels of 3D for a six-inch screen | A pixel budget, below |

**The pixel budget.** `pixel_scale()` in `main.gd` turns a screen size and a preset into
a render scale:

| Preset | Budget | 720p (0.9 MP) | 1080p (2.1 MP) | 1440p (4.6 MP) |
| --- | --- | --- | --- | --- |
| Low | 0.85 MP | 0.92 | 0.64 | 0.43 |
| Medium | 1.05 MP | 0.92 | 0.71 | 0.48 |
| High | 1.3 MP | 0.92 | 0.79 | 0.53 |
| Ultra | 1.55 MP | 0.92 | 0.87 | 0.58 |

A low-memory device gets three quarters of each budget. The dynamic governor still walks
below this when frames are short and back up to it when they are not, so the table is a
ceiling and not a setting.

**The rescue floor.** If the frame rate stays under 12 for 1.5 s the game goes straight
to the bottom — 0.5 scale, no shadows, bloom, grading, MSAA or FXAA, 150 m of draw
distance — because a device in that state will not survive nine seconds of the ladder
walking down one rung at a time. It releases after 8 s above 50 fps. `tests/rescue.gd`
stubs the frame rate to prove both directions.

**What was not the problem.** Draw calls, materials and nodes are at their 1.8 values
(382 items, 59 materials, 1219 nodes) and did not regress; the frame rate collapse came
from the four things above, not from the world getting bigger.

## 1.11: the two rules the governor was breaking

**A crash is not a performance setting.** `scaling_3d_scale` reallocates the 3D
framebuffer; on some mobile drivers doing that repeatedly is the one thing that kills the
process. The governor is now rationed — one change every 2.5 s, ten a race — and it
remembers what failed:

```
slow > fuse  ->  fail_scale = scale - 0.01;  scale -= step     (never below 0.35)
fps > 56 and scale < min(ceiling, fail_scale) -> scale += 0.05
```

**Ultra means Ultra.** The preset is not a performance dial the game may overrule while
there is resolution left to give. Order of sacrifice:

1. render scale, down to 0.35;
2. shadow distance, down to 55 m;
3. bloom and grading off below a 0.6 scale;
4. the preset itself — only at 0.35 and still under 24 fps;
5. the rescue floor — only under 12 fps for 1.5 s, i.e. a device that is failing.

## Ultra on a phone at 60

There is no setting in this codebase that makes 1440p, bloom, four shadow cascades and
60 fps happen on a 2 GB GPU at the same time, and no amount of tuning will invent one.
What the game does instead, in order, is: give the phone a pixel budget sized for a
six-inch screen (0.58–0.92 scale depending on the panel), keep every effect on, and spend
resolution — not features — to hold the frame rate. A phone that lands at 60 does it with
Ultra's effects at a reduced scale; a phone that cannot gets a smaller scale, then a
shorter shadow, then High, in that order, and never drops a feature without the frame
rate having already lost the argument.

## 1.12: race start

The frame a race begins is the only frame in the game that creates cars, lights, a
cubemap, a HUD, eight touch pads and applies the whole quality block at once. Two of
those were avoidable:

- **The reflection probe bake** (`UPDATE_ONCE`, six faces of the valley) moved out of the
  race-start frame into the countdown, and out of the game entirely on a phone that has
  not proved 55 fps.
- **`apply_quality()`** rewrote the 3D scale and reallocated the shadow atlas on every
  call even when nothing had changed. It is called at race start, so both happened there.
  Both now compare before writing.

`mark("race: cars")`, `"race: effects"`, `"race: hud"`, `"race: pads"` are written to
`user://diag.txt`, so a race-start crash reports which step it died on instead of "while
loading".

## 1.13: what changed for the phone at 13 fps

| Change | Why |
| --- | --- |
| Rescue triggers below 18 fps, not 12 | the device that reported the problem sat at 13–14 and never reached the old trigger |
| A preset change resets `scale_changes` | ten render-scale moves spent at Ultra left the governor with none at High |
| FXAA off on a 2 GB device | a full-screen pass on top of a render scale that is already soft |
| `lite` world on a 2 GB device at every preset | fewer props, not fewer effects — the alternative was the full world at 13 fps |
| Trees: 4 kinds, one extra draw call | the treeline was one silhouette repeated 78 times |

The city fix is also a performance fix: buildings that stood over the road were drawing
their faces through the whole city quarter every frame, and were being tested for
collision 70 m from the road.

## 1.14: the barrier

Two `MultiMesh`es, one material, `visibility_range_end = 180` and 72 segments on a lite
world instead of 108. The posts and rails are hidden outside 180 m because a 13 cm post is
not visible at that distance on a phone screen, and the whole thing is two draw calls.
