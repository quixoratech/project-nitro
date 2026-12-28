# Project Nitro: Beyond the Terrain

A small offline arcade rally game for Android, written in GDScript for Godot 4 with the
Compatibility renderer. Procedural terrain, seven modes, three cars, no imported
textures or models, no plugins and no network access: the whole game is about 2,000
lines of GDScript plus procedurally generated meshes and audio.

* [Run it](#run-it) · [Play](#play) · [Tests](#tests) · [Get the APK](#get-the-apk-on-your-phone) ·
  [When it breaks](#when-it-breaks) · [Layout](#project-layout) · [Docs](#documentation)

## Run it

Requires the Godot 4 editor (the project declares 4.8 features; use a build that
matches your export templates).

**Desktop / editor:** open this folder as a project and press F5. The boot screen
appears first; pick **Start game**.

**Phone:** copy the project to the device, open it in the Godot editor app, press Play.
Or install the exported APK (below).

**Controls** (keyboard, and the same actions on the on-screen buttons, which also
respond to a mouse click because touch-from-mouse emulation is enabled):

| Action | Key | Button |
|---|---|---|
| Accelerate | Up arrow | GAS |
| Brake / reverse | Down arrow | BRAKE |
| Steer | Left / Right arrow | LEFT / RIGHT |
| Nitro | Shift | NITRO |
| Drift / handbrake | Space | DRIFT |
| Cycle the camera | C | CAM |
| Reset the car | R | RESET |

The engine is running from the moment the lights go green: there is no ignition button
and nothing to press before the car will move. (E still starts the engine by hand, which
is what the automated tests use, but nothing in the game requires it.)

The actions are declared in **Project Settings → Input Map**, so they can be rebound or
mapped to a gamepad without touching code. `main.gd` only supplies the default keys
when an action has no events yet.

## Play

Win credits, then buy the Rally car (500) and the Sports car (1200). Three upgrades per
car (engine, tyres, nitro) and five paint colours live in the garage.

**Modes:** circuit race (4 cars), time trial (with a ghost of your best run),
drift challenge, exploration (20 orbs and 4 landmarks), checkpoint rush, off-road
challenge and delivery run. **Weather:** clear, rain, fog. **Time of day:** day, sunset,
night (with headlights). **Rivals:** easy, normal, hard (hard rivals use nitro and
overtake). **Graphics:** Low / Medium / High / Ultra — a phone starts at Medium and the game
keeps adapting for the whole session: under 24 fps it steps down a preset, over 55 it
steps back up, and it never climbs above the preset you chose. On a phone every preset
also caps 3D resolution, draw distance and shadow cascades.

**Maps.** Four circuits from one generator: the ring is a radius plus two harmonics,
and each map has its own, so the corners are in different places and a lap is a
different drive. Each one also brings its own terrain height, grip, ground, tree and
grass density, and its own mist in the fog.

| Map | Character |
| --- | --- |
| Neon City | the tight three-lobe ring, city blocks and neon signage, glass at night |
| Sunset Coast | a long two-lobe ring, wide sand, lower hills, city further out |
| Alpine Pass | the shortest, most technical ring, big climbs, dense trees |
| Desert Canyon | the widest ring, canyon colour, sparse cactus and rock |

**Cameras.** Chase, Close (the low over-the-shoulder rig), Hood, Bumper and a slow
Cinematic orbit. Cycle them from the menu, the settings screen or the CAM button during
a race; the choice is saved with the profile.

**The map has an edge.** Jersey barriers follow the road at a fixed distance all the way
round, with a physics clamp behind them, and the minimap draws the boundary. There is no
longer anywhere to drive off the generated world.

## Tests

```sh
GODOT=/path/to/godot ./tests/run_all.sh
```

Each script in `tests/` is a headless `SceneTree` and returns a non-zero exit code when
an assertion fails. `tests/save.gd` and `tests/selftest.gd` are the ones with real
assertions; the rest are diagnostics that print numbers for a human to read. See
[TESTING.md](TESTING.md) for what is covered and what is not, and note that the tests
use the same `user://` folder as the game — they keep one backup of your profile as
`user://save.before-tests.json`.

## What it looks like

Compatibility renderer, no textures beyond procedural noise: the budget is a phone.
Interiors of the look that matter:

* **Paint** - metallic base, Fresnel lacquer lobe, distance-faded flake.
* **City** - seven tower silhouettes with set-backs and cornices, instanced at street
  scale, windows lit after dark, neon signage on the blocks.
* **Wet road** - puddle-masked gloss with a planar reflection from a mirrored camera
  on High and Ultra — desktop only: it is a second render of the scene, and on a phone
  it cost more than the whole rest of the frame.
* **Ground** - every terrain chunk carries collision, the whole map inside the
  barriers, not just the corridor around the road.
* **Rocks** - twelve-sided, two noise displacements (a broad shape and a tight chip),
  per-facet shading and moss on upward faces, turned and scaled per instance, and set
  19 m or more back from the tarmac.
* **Night** - additive headlight beams, bloom on the emissive lamps and signs.
* **Speed** - radial motion blur above 50 km/h, stronger on nitro.

Four presets (Low to Ultra) control all of it, and every preset trades 3D resolution
before it trades detail. See `MOBILE_OPTIMIZATION.md` for the table.

## Get the APK on your phone

Every push to `main` (and every `v*` tag) builds an APK on GitHub's runners and
publishes it as the asset of the rolling **latest-build** release:
<https://github.com/quixoratech/project-nitro/releases/tag/latest-build>

1. Open that link on the phone and tap **ProjectNitro.apk**.
2. Open the download and allow installing from that source.
3. Android 7.0 or newer.

The APK is signed with the development key committed in `signing/nitro-dev.p12`, the
same identity on every build, so a new build installs straight over the previous one
and keeps your profile. Repository secrets (`ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_USER`, `ANDROID_KEYSTORE_PASSWORD`) take precedence if they are set.

**If the phone says "invalid APK signature"**, the copy already installed was signed by
a different identity — every build before 1.3 was. Uninstall Project Nitro once
(uninstalling erases the profile), then install. From this build on, updates install
over each other. Before blaming the file, compare its size and SHA-256 with the release
notes: the workflow downloads the published asset back and verifies it, so a truncated
download is a phone-side problem.

## Build the APK yourself

`export_presets.cfg` holds the Android preset (arm64 + armv7, package
`org.projectnitro.game`). It deliberately contains no keystore or password, so pass one
at export time:

```sh
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$HOME/keys/nitro-release.jks
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=nitro
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...   # from your password manager
godot --headless --path . --export-release "Android" ProjectNitro.apk
```

You need the Godot 4.4.1 editor, the matching export templates (Editor > Manage Export
Templates), OpenJDK 17 and an Android SDK with build-tools. Signing is explained in
[signing/README.md](signing/README.md) — read it before publishing anything: the release
key that used to be committed here is compromised and must not be reused.

## When it breaks

The boot screen is the diagnostic surface, because a phone gives you nothing else:

* **Last step reached** — the game writes its startup stage to `user://stage.txt`, so a
  crash before the menu tells you which step died.
* **Start in Safe mode** — low quality, no sound, no decorations, no weather. Rules out
  the renderer and the audio synthesis.
* **Erase save data** — removes the profile and the ghost. Use this when the game will
  not start because of a damaged save; a phone has no file manager to do it by hand.
* **Menu → Reset profile** does the same from inside the game (it asks twice).

Save files, all in `user://` (`/data/data/org.projectnitro.game/files` on Android):

| File | Contents |
|---|---|
| `save.json` | profile: credits, cars, upgrades, records, settings |
| `save.bak` | previous good save, used automatically if `save.json` is unreadable |
| `ghost.dat` | best time-trial run for the ghost |
| `stage.txt` | last startup step reached |
| `safe.txt` | `1` when the boot screen chose safe mode |
| `sfx_cache/` | generated audio, so only the first launch pays for it |

Saves are written to a temporary file and renamed into place, and every value is
validated and clamped on load, so a torn or hand-edited save cannot stop the game from
starting.

## Project layout

| File | Role |
|---|---|
| `boot.gd` / `boot.tscn` | main scene: start, safe mode, erase save |
| `main.gd` | game state, menu and HUD, modes, race logic, save/load |
| `car.gd` | `VehicleBody3D` car, physics, AI driver, car stats |
| `world.gd` | procedural terrain chunks and LOD, props, collision |
| `scenery.gd`, `decor.gd`, `routes.gd`, `extras.gd` | landmarks, water and flags, cross-country roads, road mesh/particles/orbs |
| `look.gd` | all procedural meshes, materials and shaders |
| `sound.gd` | synthesised effects and music, bus volumes |
| `minimap.gd` | minimap and world-map drawing |
| `tests/` | headless tests, skipped at export |

## Documentation

* [CHANGELOG.md](CHANGELOG.md) — what each development phase added
* [TESTING.md](TESTING.md) — how to run the tests and what they do and do not cover
* [TEST_REPORT.md](TEST_REPORT.md) — historical log of manual verification runs
* [DEPENDENCIES.md](DEPENDENCIES.md) — engine, plugins and their licenses
* [MOBILE_OPTIMIZATION.md](MOBILE_OPTIMIZATION.md) — what keeps it fast on a 3 GB phone
* [signing/README.md](signing/README.md) — release keystore handling

## License

No license has been chosen yet, which means all rights are reserved by default. Add one
(MIT or Apache-2.0 would match the dependencies) before publishing or accepting
contributions.
