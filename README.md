# Basic Racer

A comic-style arcade racer made with Godot 4.8 and GDScript. Four selectable Kayque rally cars and the detailed CC0-based drivers are self-contained glTF assets with embedded materials; tracks and scenery remain procedurally generated.

## Tracks

Choose one of three elevated tracks in the start menu:

1. **Alpine Ring** - about 879 m, flowing alpine roads, elevation, and pine forests
2. **Canyon Sprint** - about 948 m, technical desert roads, cacti, and rock formations
3. **Rally Valley** - about 834 m, loose dirt, jumps, and forest scenery

Every car can be used on every track. The selected car and driver are retained when switching tracks during the same session.

The layouts are designed for laps of roughly one minute, depending on driving style. They include real elevation, sloped collision surfaces, and embankments. Continuous two-tone guardrails with collision line both sides of every track, preventing the car from driving off the elevated layout. The collision barriers are raised through each jump approach, flight path, and landing runout.

Slope-aware handling preserves momentum on hills and lets gravity assist downhill acceleration instead of artificially slowing the car.

Use the mouse, arrow keys and **Enter**, press **Z** / **C** to cycle cars, or press **1**, **2**, or **3** for quick track selection with the current car.

## Driver avatars

The start menu includes male and female anime-style driver portraits in portrait-only circular buttons; border color and thickness show the selection. Both characters are explicitly adults (**21+**) and wear sporty, fitted but non-explicit racing outfits. Click a portrait or press **Q** / **E** to change the selected driver. The choice is reflected in the selected car by a detailed textured 3D model with a sculpted anime face, layered hair, gloves, custom racing garments, and a seated pose. It is retained while switching tracks during the same session. The drivers are customized from the CC0 VRoid HairSample references documented in [`assets/models/LICENSES.md`](assets/models/LICENSES.md).

## Cars

Choose one of four **CC0 Kayque Rally Cars** before choosing a track. Click a car card or press **Z** / **C** to cycle through them. Each has its own body style, source dimensions, and slightly different arcade handling:

- **Pitanga — FWD:** stable compact hatchback with predictable grip and calm steering; approximately **152 km/h** top speed
- **Facho — RWD:** agile coupe with stronger acceleration, sharper steering, and the easiest handbrake drift; approximately **167 km/h**
- **Serrano — AWD:** balanced turbo sedan with strong braking and all-surface traction; approximately **159 km/h**
- **Baixio 28 — AWD:** raised off-road hatchback with long-travel soft suspension and the best loose/off-road grip; approximately **145 km/h**

The presets in `scripts/car_catalog.gd` record the source mass and apply its wheelbase, track width, center of gravity, and wheel radius, with acceleration, grip, steering, and suspension tuned to each car's power-to-weight character. **FWD/RWD/AWD labels identify the source vehicles**; their character is approximated through load, grip, and steering presets rather than a mechanical torque-split simulation. Steering angle progressively decreases with speed. Rally Valley remains loose dirt with rolling resistance, but no track forces a particular car.

All four GLBs have embedded textures and separate `Wheel_FL`, `Wheel_FR`, `Wheel_RL`, and `Wheel_RR` meshes. Their Godot import settings also use **Embed as Basis Universal**, avoiding loose extracted PNG dependencies. The game wraps the wheels in steering/suspension pivots, retains independent spin, hides the baked blob shadows, and makes the dark glass slightly more transparent so the selected driver remains visible.

## Vehicle dynamics and suspension

The car uses a custom load-sensitive vehicle model with separate longitudinal and lateral motion, front/rear tire slip angles, surface-dependent grip, and yaw inertia. Tire forces respond to total planar slip, including low-speed side slides and wall recovery; steering also behaves correctly in reverse. Acceleration, braking, and cornering calculate longitudinal and lateral load transfer, which changes the available tire grip.

Each wheel has a raycast spring/damper with measured travel, compression/extension limits, and a normalized load. The body and driver form the sprung mass while the wheels remain unsprung. Dynamic struts, independent wheel travel and spin, steering visuals, chassis pitch/roll/heave, and landing impulses make the calculated suspension visible. The handbrake reduces rear grip and locks the rear-wheel visuals while the front wheels continue rolling.

Drive off a crest or a ramp and the car retains its full 3D momentum under gravity, with only limited aerodynamic pitch/yaw control. Landing applies a suspension and speed impulse based on impact velocity. A short contact grace period filters tiny mesh seams without suppressing real jumps, and **AIR!** appears during sustained flight.

Rally Valley contains **two striped collision ramps**, each 7 m long and 0.95 m high. Their approach, airborne corridor, and 45 m landing runout use raised guardrail collision to keep the car contained.

## Timer and best times

The HUD shows the current lap time, last lap, and best lap. Completing a lap records its time. The start menu lists the **five best times for each track**, saved automatically in `user://best_times.cfg`. Records are per track and shared across car choices, not separate leaderboards per car.

The elevated track set uses a new best-time table, so records from the old layouts are not mixed in. Restarting with **R** resets the current timer without recording the incomplete lap. Opening the track menu stops the timer; choosing a track starts a fresh one.

## Drifting

Hold **accelerate and brake together** to pull the handbrake. You can use **Space** as the brake, including **W + Space** for drifting. The car keeps its momentum with reduced tire grip, allowing it to slide while you steer. Release the handbrake to regain grip. A **DRIFT!** indicator appears when the car is actually sliding.

## 3D models and reproducible sources

The self-contained models are in `assets/models/`:

- `cars/car_pitanga.glb`, `car_facho.glb`, `car_serrano.glb`, and `car_baixio.glb` - selectable Kayque cars with embedded textures and separate wheel meshes
- `race_car.glb` - original procedural body, cockpit, wheel assemblies, and steering pivots, retained as a legacy fallback rather than a menu choice
- `driver_male.glb` and `driver_female.glb` - detailed, seated anime drivers with embedded face/hair textures and custom racing outfits

![Detailed race car and driver models](docs/model-previews.jpg)

Source, modification, and license details are in [`assets/models/LICENSES.md`](assets/models/LICENSES.md). The game needs none of the development inputs or Python packages below.

### Rebuild the legacy race car

`tools/create_models.py` builds only the original procedural race car and also provides the shared modeling helpers used by the driver script. It does not overwrite the detailed drivers or the four selectable Kayque cars. Run with Blender 5.x from the repository root:

```bash
flatpak run --filesystem="$PWD" org.blender.Blender \
  --background --factory-startup --python-exit-code 1 \
  --python tools/create_models.py
godot --headless --path . --import
```

### Rebuild the detailed drivers

The drivers use the pinned, license-checked CC0 VRoid HairSample models as their anime reference. Install Pillow (`python3-pil` on Debian/Ubuntu) and Blender 5.x, then run this Bash pipeline from the repository root:

```bash
set -euo pipefail
build_dir="$(mktemp -d /tmp/basic-racer-driver-build.XXXXXX)"
python3 tools/fetch_driver_sources.py --output "$build_dir"

for gender in female male; do
  if [ "$gender" = female ]; then sample=Female; else sample=Male; fi
  python3 tools/prepare_driver_textures.py \
    --vrm "$build_dir/HairSample_${sample}.vrm" \
    --output "$build_dir/${gender}_textures" \
    --gender "$gender"

  flatpak run --filesystem="$PWD" --filesystem="$build_dir" \
    org.blender.Blender --background --factory-startup --python-exit-code 1 \
    --python tools/build_detailed_driver.py -- \
    --model "$build_dir/HairSample_${sample}.vrm" \
    --textures "$build_dir/${gender}_textures" \
    --output "$build_dir/driver_${gender}" \
    --gender "$gender"
done

# Install only after both fresh outputs pass structural/geometry/license checks.
python3 tools/validate_driver_glb.py --directory "$build_dir"
cp "$build_dir/driver_female.glb" assets/models/driver_female.glb
cp "$build_dir/driver_male.glb" assets/models/driver_male.glb
python3 tools/validate_driver_glb.py --directory assets/models
godot --headless --path . --import
printf 'Editable Blender scenes and previews retained in %s\n' "$build_dir"
```

Each Blender run also saves an editable `.blend` and full-body/face verification renders beside its temporary GLB. The fetch script verifies the pinned SHA-256 hashes and embedded CC0 metadata before any source is used. A fresh build directory and `set -e` prevent failed builds from copying stale outputs. Triangle order can vary between Blender exports, so `tools/validate_driver_glb.py` checks the GLB structure, embedded textures, metadata, and geometry counts instead of requiring byte-identical output hashes.

## Run

From this directory (the import step is required after a clean checkout or any GLB replacement):

```bash
godot --headless --path . --import
godot --path .
```

## Controls

- **Z / C** in the menu: previous / next car (or click a car card)
- **Q / E** in the menu: previous / next driver
- **1 / 2 / 3** in the menu: quick-start Alpine, Canyon, or Rally with the selected car
- **W** or **Up arrow**: accelerate
- **S**, **Down arrow**, or **Space**: brake / reverse
- **W + S**, **W + Space**, **Up + Down**, or **Up + Space**: handbrake drift
- **A, D** or **Left, Right arrows**: steer
- **R**: restart the race
- **Esc**: return to the car/driver/track menu

### Changing controls

Open **Controls** in the start menu to rebind each displayed key slot for acceleration, braking/reverse, steering, and restart. Click a key button and press its replacement; **Esc** cancels the pending change and always remains the fixed menu/back key. Duplicate assignments and modifier-only keys are rejected with an explanation. **Reset defaults** restores the complete default layout, including **Space** as an alternative brake.

Changes are applied to the InputMap and the HUD hint immediately and are saved in `user://controls.cfg`. Drifting always uses the currently assigned accelerate and brake actions together.

The guardrails keep the car on the elevated track, including during drifts and wall impacts. Pass all three checkpoints and cross the checkered start/finish line to complete a lap.

## Native Linux build

A standalone build is generated at:

```text
build/linux/basic-racer.x86_64
```

Rebuild it with:

```bash
godot --headless --path . --import
godot --headless --path . --export-release "Linux" "build/linux/basic-racer.x86_64"
```
