# Country Roads: Open World

An Android-first 3D countryside driving game project built with Godot 4.3.
It contains a 1,400 m x 1,400 m countryside, four districts, ten vehicle
types, taxi and food-delivery jobs, timed tours, AI traffic, a garage,
fuel/repair systems, touch controls, a minimap and persistent progression.

> Source implementation is not the same as a verified playable release.
> Import, headless tests, Android export, installation, gameplay and device
> performance are separate verification stages.

## Quick start

1. Install the standard Godot 4.3 editor.
2. Open Godot → Import → select this folder's `project.godot`.
3. Wait for resource import.
4. Press Play (F5), then choose **START DRIVING**.

Keyboard controls:

| Action | Keys |
| --- | --- |
| Accelerate / Brake-Reverse | W / S (or Up / Down) |
| Steer | A / D (or Left / Right) |
| Handbrake | Space |
| Camera mode | C |
| Interact (refuel, garage, enter/exit) | E |
| Horn | H |
| Map | M |
| Pause | Esc |

## Android build

The Android ARM64 debug export preset is in `export_presets.cfg`.
Package ID: `com.huzaib.countryroads`; orientation: landscape.

A GitHub Actions workflow is included at
`.github/workflows/godot-android.yml`. It is intended to import the project,
run headless checks, export a debug APK, verify APK signing/package metadata,
and upload a short-retention artifact. The workflow has **not yet been run
successfully**, so no APK is currently verified or available.

After a successful run, open the repository's Actions tab and download the
`CountryRoads-Android-debug` artifact. This is a test/debug package, not a
store release.

## Game content

- **Four districts:** Green Valley, Old Village, Modern Town and Mountain Pass.
- **Ten vehicle types:** hatchback, sedan, sports coupe, pickup, SUV, delivery
  van, classic, off-roader, luxury and performance.
- **Thirty jobs:** fourteen taxi fares, twelve food deliveries and four tours.
- **Traffic:** five lane loops, obstacle braking and distance-based updates.
- **Progression:** earn money, buy vehicles, refuel, repair damage and save.
- **On foot:** leave the car, walk with touch controls and re-enter it.
- **World map:** district roads, player marker and current objective.

## Target-performance direction

The intended target is a Galaxy M15 5G with 6 GB RAM. The project uses
Godot's Mobile renderer, a 100 x 100 terrain grid, MultiMesh world dressing,
distance-based traffic updates and configurable traffic/shadow/anti-aliasing
settings. These are design choices, not measured performance results.
Sustained play still needs testing on the physical phone.

## Project structure

```
CountryRoads/
├── project.godot
├── export_presets.cfg
├── scenes/
├── scripts/
│   ├── systems/
│   ├── vehicles/
│   ├── player/
│   ├── world/
│   ├── traffic/
│   ├── missions/
│   └── ui/
├── assets/audio/
├── tests/smoke_test.gd
└── tools/gen_audio.py
```

## Verification

After importing the project:

```bash
godot --headless --editor --path . --quit
godot --headless --path . --script res://tests/smoke_test.gd
```

The smoke test checks script/resource loading, vehicle definitions,
road-aligned traffic waypoints, mission-point pools and selected source
contracts. It does not prove rendered visuals, physics feel, touch interaction,
save/load in a live session or target-device performance.

## Production status

See `PRODUCTION_STATUS.md` for the TODO, changelog, risk log and test log.
Procedural vehicle and environment art remain in use; visual quality needs an
in-motion review before release approval.