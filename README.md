# Basic Racer

A comic-style arcade racer made with Godot 4.8 and GDScript. The original race car and the detailed CC0-based drivers are self-contained Blender glTF assets with embedded materials; tracks and scenery remain procedurally generated.

## Tracks

Choose one of three elevated tracks in the start menu:

1. **Alpine Ring** - about 879 m, flowing alpine roads, pine forests, and a detailed race car
2. **Canyon Sprint** - about 948 m, technical desert roads, cacti, rock formations, and a detailed race car
3. **Rally Valley** - about 834 m, loose dirt, jumps, forest scenery, and a separate rally car

The layouts are designed for laps of roughly one minute, depending on driving style. They include real elevation, sloped collision surfaces, and embankments. Continuous two-tone guardrails with full-height collision line both sides of every track, preventing the car from driving off the elevated layout.

Slope-aware handling preserves momentum on hills and lets gravity assist downhill acceleration instead of artificially slowing the car.

Use the mouse, arrow keys and **Enter**, or press **1**, **2**, or **3** for quick track selection.

## Driver avatars

The start menu includes male and female anime-style driver portraits in portrait-only circular buttons; border color and thickness show the selection. Both characters are explicitly adults (**21+**) and wear sporty, fitted but non-explicit racing outfits. Click a portrait or press **Q** / **E** to change the selected driver. The choice is reflected in either car by a detailed textured 3D model with a sculpted anime face, layered hair, gloves, custom racing garments, and a seated pose. It is retained while switching tracks during the same session. The drivers are customized from the CC0 VRoid HairSample references documented in [`assets/models/LICENSES.md`](assets/models/LICENSES.md).

## Cars

- **Race car:** original Blender formula-style model with sculpted bodywork, multi-element wings, suspension, cockpit and halo, mirrors, LED lights, detailed brake assemblies, and animated wheels
- **Rally car:** taller body, large tires, roof light pod, bull bar, mudflaps, and a rear-mounted spare wheel

The rally car has different handling and retains more grip on loose surfaces. Rally Valley also has a loose dirt surface and rolling resistance. Forward top speed is approximately **173 km/h** for the race car and **144 km/h** for the rally car. Above **24 m/s**, progressive steering assistance keeps fast corners controllable; normal-speed and handbrake steering are unchanged.

## Timer and best times

The HUD shows the current lap time, last lap, and best lap. Completing a lap records its time. The start menu lists the **five best times for each track**, saved automatically in `user://best_times.cfg`.

The elevated track set uses a new best-time table, so records from the old layouts are not mixed in. Restarting with **R** resets the current timer without recording the incomplete lap. Opening the track menu stops the timer; choosing a track starts a fresh one.

## Drifting

Hold **accelerate and brake together** to pull the handbrake. You can use **Space** as the brake, including **W + Space** for drifting. The car keeps its momentum with reduced tire grip, allowing it to slide while you steer. Release the handbrake to regain grip. A **DRIFT!** indicator appears when the car is actually sliding.

## 3D models and reproducible sources

The self-contained models are in `assets/models/`:

- `race_car.glb` - original body, cockpit, four separate wheel assemblies, and steering pivots
- `driver_male.glb` and `driver_female.glb` - detailed, seated anime drivers with embedded face/hair textures and custom racing outfits

![Detailed race car and driver models](docs/model-previews.jpg)

Source, modification, and license details are in [`assets/models/LICENSES.md`](assets/models/LICENSES.md). The game needs none of the development inputs or Python packages below.

### Rebuild the race car

`tools/create_models.py` builds only the original race car and also provides the shared modeling helpers used by the driver script. It does not overwrite the detailed drivers. Run with Blender 5.x from the repository root:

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

- **W** or **Up arrow**: accelerate
- **S**, **Down arrow**, or **Space**: brake / reverse
- **W + S**, **W + Space**, **Up + Down**, or **Up + Space**: handbrake drift
- **A, D** or **Left, Right arrows**: steer
- **R**: restart the race
- **Esc**: return to track selection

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
