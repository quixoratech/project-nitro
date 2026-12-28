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
