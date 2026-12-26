Compatibility renderer (no Vulkan path). Terrain split into 48 m chunks with two detail
levels, dithered across a 14 m overlap so the swap is not a pop; all chunks are
preloaded because the map is small. Scenery uses 4 MultiMeshes. CPU particles, no
textures on geometry except procedural noise, and no dynamic lights besides the sun.
Shadows only on Medium and High. Camera distance, fog, render scale and the FPS cap
change per preset.

## Presets

| | Render scale | FPS cap | Shadows | Glow | Fog density | Camera far |
|---|---|---|---|---|---|---|
| Low | 60% | 30 | no | no | 0.007 | 220 |
| Medium | 80% | 45 | yes | yes | 0.0045 | 320 |
| High | 100% | 60 | yes | yes | 0.003 | 450 |

Low is chosen automatically below 5 GB of RAM, and it lowers the 3D scale by 5% at a
time (down to 45%) if the frame rate stays under 25 for three seconds. Safe mode
forces Low and turns off sound, decorations, weather and shader normals.

## Still missing

Streamed chunk loading, occlusion culling, mesh LOD beyond the near/far terrain split,
and object pooling beyond the fixed particle emitters. Reflections are a second camera
mirroring into the water only, and only on High.
