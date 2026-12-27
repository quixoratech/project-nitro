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
| 3D render scale | 0.55 (drops to 0.42, recovers to 0.55) | 0.72 | 0.88 | 1.0 |
| Draw distance | 180 m | 300 m | 460 m | 620 m |
| Shadows | off | 2 splits, 65 m | 4 splits, 100 m | 4 splits, 150 m |
| Terrain second detail layer | off | on | on | on |
| Sky second cloud layer + halo | off | on | on | on |
| Headlight beams | off | on | on | on |
| Grass | off | on | on | on |
| Reflection probe | off | off | on | on |
| Road mirror (wet) | off | off | on (non-mobile) | on |
| Motion blur | off | on | on | on |
| Bloom | off | off | on | on |

The frame-rate governor starts at whichever preset was saved, drops the 3D scale by
0.05 after three seconds under 26 fps, and gives it back after two and a half seconds
above 48. It never changes the preset during a race: the preset is tuned once, four
seconds in, and then saved.
