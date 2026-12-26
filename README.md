# Project Nitro: Beyond the Terrain (first playable core)
## Run on your phone
Godot 4.8 editor app > Import > ProjectNitro.zip > pick an empty folder > press Play.
## Play
Touch buttons; keyboard: arrows, Shift nitro, Space drift, R reset. Win credits to buy the Rally and Sports cars.
## Android APK (untested)
Install export templates, then Project > Export > Android.
## Graphics
Low: 60% scale, 30 FPS cap. Medium: 80%, 45. High: 100%, 60, shadows and glow. Low is picked under 5 GB RAM.
## Added in Phase 2
Circuit, time trial, drift and exploration (20 orbs) modes; rain and fog; water crossing; road markings; paint and three upgrades per car; synthesized sound and music with volume sliders; minimap; collision sparks and camera shake.
## Remaining from the spec
Cave network, bridges, shortcuts, extra routes, abandoned structures, checkpoint-race and off-road modes, missions, smarter AI (no overtaking or avoidance), cinematic menu and world map screens, day/night, heat haze, reflections, LOD, streamed chunk loading, object pooling beyond fixed particle emitters, export preset.
## Added in Phase 4
Day, sunset and night with headlights; three rival levels with lanes, avoidance and nitro on Hard; checkpoint rush mode; start gantry, two jump ramps, desert ruins, radio mast and windmill. Automatic safe mode removed.
Still missing: cave network, bridges, shortcuts, world map screen, missions, LOD, streamed loading, reflections, export preset.
## Added in Phase 5
Two cross-country roads with a bridge and a cave, four landmarks to discover in Exploration (200 credits each), and a world map with region starts.
Still missing: missions beyond discovery, LOD, streamed loading, reflections, export preset.
## Added in Phase 6
Distant terrain uses a low-detail mesh; Low lowers resolution further if FPS stays under 25; FPS readout; countdown with beeps; clearer results.
## Added in Phase 7
Driver profile with stats and 8 achievements; car damage (below 40% the car smokes and loses power; a new race repairs it); steering sensitivity.
## Added in Phase 8
Off-road challenge (10 flags off the road, 75 s, 300 credits) and Delivery run (4 landmarks in order, 450 credits).
## Added in Phase 10
Time trial shows a ghost of your best run. The race pauses if the app loses focus; tap Pause to resume.
## Final build
### Install the APK
Open ProjectNitro.apk on the phone and allow installs from that source. Android 7.0 or newer. It keeps its own save, separate from the editor.
### Rebuild
export_presets.cfg is included. Sign with signing/key.jks (alias nitro, password android) so an update installs over this APK.
### Not built
Streamed map loading, reflections, heat haze, cinematic menu scenes, obstacle avoidance beyond other cars, Terrain3D, Effekseer and voxel plugins.
## Version 1.2 graphics
Procedural noise terrain; normal maps (ground, road, rocks); roughness variation (paint, rust); ambient occlusion baked into vertex colours and a contact shadow (SSAO is not available); sun shadows (Medium, High); backlit flags; mirrored-camera water reflection (High); water caustics; rim light on paint; height fog (volumetric fog is not available); glow (Medium, High); ACES tone mapping.
