# Basic Racer

A comic-style arcade racer made with Godot 4.8 and GDScript. Four selectable Kayque rally cars and the detailed waitress driver are self-contained glTF assets with embedded materials. Tracks and the handling arena are procedural; scenery combines curated CC0 GLBs with original procedural terrain and rounded landforms. The waitress uses her explicitly documented custom VRoid license.

## Tracks

Choose one of three elevated race tracks or the open handling arena in the start menu:

1. **Alpine Ring** - about 1,086 m, flowing alpine roads, elevation, pine forests, and snowy rounded peaks
2. **Canyon Sprint** - about 1,114 m, technical desert roads, cacti, rocks, and rounded ochre hills
3. **Rally Valley** - about 1,024 m, loose dirt, two jumps, meadows, and forest scenery
4. **Handling Lab** - a 220 × 160 m free-roam arena with asphalt, dirt, grass, sand, ice, and open runoff

Every car can be used on every track and in the Handling Lab. The selected car is retained when switching tracks during the same session, and the waitress remains the fixed driver.

The Handling Lab is intentionally **not a timed lap track**. Its flat, solid floor and visible perimeter let you compare acceleration, braking, and cornering without falling off an elevated road. Each surface changes grip, rolling resistance, traction, and/or the speed limit; the HUD shows the surface currently under the car. Ice has low grip and longer braking, while sand and grass add substantial drag. The three race tracks retain their existing best-time tables; free roam never records a lap.

While driving in the Handling Lab, **Esc** opens a live handling-test panel in place of the driver preview. Its **20–50° steering slider** adjusts in **0.5° steps** and applies the same calculated angle to the tire physics and visible front wheels. Independent **Front grip** and **Rear grip** sliders scale each axle's **maximum tire force** from **50–150%** in **5% steps**, with **100%** as the default; they do not change cornering stiffness. All three values are remembered **per car for the current session only**. **Reset all to defaults** restores the catalog angle and **100% / 100%** grip, while **Resume test** or a second **Esc** continues the existing run with its position, timer, speed, velocity, lateral speed, steering, yaw, and assistance state preserved. The HUD shows the current and default steering and front/rear grip values. Normal race tracks always restore catalog steering, **100% / 100%** grip, and legacy wheel visuals; test overrides are never written to disk.

The layouts are designed for laps of roughly one minute, depending on driving style and car. They include real elevation and sloped collision surfaces. **No visible guardrails are instantiated on the race tracks.** Irregular natural banks, a continuous rolling heightfield, and a joined outer ground surface provide containment without rectangular terrain holes or overlapping verge colliders. Natural banks rise through each jump approach, flight path, and landing runout.

Slope-aware handling preserves momentum on hills and lets gravity assist downhill acceleration instead of artificially slowing the car.

In Racing Mode, use the mouse, arrow keys and **Enter**, press **Z** / **C** to cycle cars, or press **1**, **2**, **3**, or **4** for quick track/arena selection with the current car.

## Mode selection and story sample

Startup opens a **mode-selection menu** with two visible choices by default:

- **Story Mode** plays a five-line visual-novel sample starring Mina, the waitress. The first two garage lines use an original layered Krita painting and a separate six-second skinned `Invitation_Idle` clip with subtle breathing, head movement, and a small reach toward the invitation. Later scenes hold the approved standing pose against the Alpine road and start gate. **Enter** advances the dialogue and can be remapped under **Controls**. Completing the sample presents an Alpine Ring reward with **Race Alpine Ring** and **Replay story** buttons. The completed reward is retained for the current game session; story navigation never writes a lap record.
- **Alternative Story — hidden by default** adds the separate five-line **Canyon Challenge**, in which Mina accepts an anonymous rival's canyon-record challenge. Enable **Show alternative storyline** under **Controls** to reveal its mode-menu button; disable the checkbox to hide it again. The preference is saved automatically. This variant reuses the garage artwork but replaces the animated 3D character with a transparent bust portrait derived from the user-selected closed-suit racing-driver image. The same portrait appears in all five steps and the reward; neither the source photo background nor the other local JPEG is used. It adds a procedural comic-canyon backdrop and has an independent session reward with **Race Canyon Sprint** and **Replay story** buttons. The original story and its Alpine Ring reward remain available and unchanged.
- **Racing Mode** opens the existing car/track menu. All three race tracks and the Handling Lab remain available without a story unlock. A **Modes** button returns to mode selection.

**Esc** leaves the visual novel for the mode menu. During a race, **Esc** still returns to the racing car/track menu; in the Handling Lab, **Esc** again resumes the test from the handling panel.

## Waitress driver

The waitress is the only driver offered; there is no male option or driver-cycling key. The racing menu contains a live 3D visualization of the dedicated static `driver_female_menu.glb`, with independent studio lighting, a camera, a pedestal, and a gentle side-to-side turntable. The original Story Mode uses the separate skinned `driver_female_story.glb`: the garage plays its invitation loop without a turntable, while Alpine/start/reward hold frame zero and retain the gentle turntable. Advancing between the two garage lines does not restart the clip, and closing a preview pauses both rendering and animation. The optional alternative story uses only its separate transparent image portrait and hides/disables this 3D preview; the racing-menu and seated-driver models are unchanged. Every car uses the separate seated `driver_female.glb`, with a sculpted anime face, preserved dark-purple hair, gold eyes, clips/star accessories, gloves, full blue/gold racing sleeves, and a seated pose. The standing variants preserve the approved fitted outfit and full-resolution PBR/normal textures. She is explicitly an adult (**21+**) and the game keeps the presentation non-explicit. Exact sources, modifications, and license terms are documented in [`assets/models/LICENSES.md`](assets/models/LICENSES.md).

## Cars

Choose one of four **CC0 Kayque Rally Cars** before choosing a track. Click a car card or press **Z** / **C** to cycle through them. Each has its own body style, source dimensions, and slightly different arcade handling:

- **Pitanga — FWD:** stable compact hatchback with predictable grip and calm steering; approximately **152 km/h** top speed
- **Facho — RWD:** agile coupe with stronger acceleration, sharper steering, and stability-assisted cornering; approximately **167 km/h**
- **Serrano — AWD:** balanced turbo sedan with strong braking and all-surface traction; approximately **159 km/h**
- **Baixio 28 — AWD:** raised off-road hatchback with long-travel soft suspension and the best loose/off-road grip; approximately **145 km/h**

The presets in `scripts/car_catalog.gd` record the source mass and apply its wheelbase, track width, center of gravity, and wheel radius, with acceleration, grip, steering, and suspension tuned to each car's power-to-weight character. **FWD/RWD/AWD labels identify the source vehicles**; their character is approximated through load, grip, and steering presets rather than a mechanical torque-split simulation. Maximum steering lock is approximately **32.1° for Pitanga/Serrano**, **34.4° for Facho**, and **35.5° for Baixio 28**—about 7–8% more than before. These remain the catalog defaults when using the Handling Lab's session-only steering and grip controls. Steering angle progressively decreases with speed, and the existing stability assistance remains active. Rally Valley remains loose dirt with rolling resistance, but no track forces a particular car.

All four GLBs have embedded textures and separate `Wheel_FL`, `Wheel_FR`, `Wheel_RL`, and `Wheel_RR` meshes. Their Godot import settings also use **Embed as Basis Universal**, avoiding loose extracted PNG dependencies. The game wraps the wheels in steering/suspension pivots, retains independent spin, hides the baked blob shadows, and makes the dark glass slightly more transparent so the waitress remains visible.

## Vehicle dynamics and suspension

The car uses a custom load-sensitive vehicle model with separate longitudinal and lateral motion, front/rear tire slip angles, surface-dependent grip, and yaw inertia. Full-3D, momentum-preserving velocity updates prevent slope/contact reconstruction spikes, while rolling and aerodynamic drag are applied exactly once. Tire forces respond to total planar slip, including low-speed lateral motion and wall recovery; steering also behaves correctly in reverse. Acceleration, braking, and cornering calculate longitudinal and lateral load transfer, which changes the available tire grip.

Each wheel has a raycast spring/damper with measured travel, compression/extension limits, and a normalized load. The body and driver form the sprung mass while the wheels remain unsprung. Dynamic struts, independent wheel travel and spin, steering visuals, chassis pitch/roll/heave, and landing impulses make the calculated suspension visible. All four wheel visuals continue rolling during ordinary braking. Stability assistance limits normal cornering slip angle, yaw, and body roll to help prevent a spin-out.

Drive off a crest or a ramp and the car retains its full 3D momentum under gravity, with only limited aerodynamic pitch/yaw control. Upward takeoffs preserve the valid ramp tangent; abrupt lip/seam normals cannot replace it. Landing measures closing speed along the floor normal and applies a persistent tangential speed impulse while the suspension absorbs the normal impact. A short contact grace period filters tiny mesh seams without suppressing real jumps, and **AIR!** appears during sustained flight. Race resets and track changes refresh floor contact at the new spawn so the previous track's slope cannot affect the first driving tick.

Rally Valley contains **two striped collision ramps**, each 7 m long and 1.20 m high. Their approach, airborne corridor, and 45 m landing runout use raised natural terrain collision to keep the car contained.

## Timer and best times

The HUD shows the current lap time, last lap, and best lap on the three race tracks. Completing a lap records its time. The start menu lists the **five best times for each race track**, saved automatically in `user://best_times.cfg`. Records are per track and shared across car choices, not separate leaderboards per car. Handling Lab shows **Free roam**, **No lap timer**, and the current surface instead, and does not add a fourth record table.

The redesigned track set uses **`times_v3`**, so records from the old layouts are not mixed in. Existing **`times_v2`** records and unrelated save data are preserved on disk rather than deleted or migrated into incomparable leaderboards. Restarting with **R** resets the current timer without recording the incomplete lap. Opening the track menu stops the timer; choosing a track starts a fresh one.

## Braking and cornering

Use **S**, **Down**, or **Space** (or the remapped **Brake** keys) for ordinary braking and reverse. Releasing the throttle applies moderate, surface-aware engine braking that remains clearly weaker than the service brake. While steering, lift-off and braking smoothly improve turn-in and tire response, with a stronger effect under braking. The assistance requires measured deceleration, scales down on low-grip surfaces, and fades smoothly when power is reapplied; top speed is unchanged. There is no handbrake, controlled-slide input, or accelerate+brake handling shortcut. Stability assistance limits normal cornering to about **18° of surface-plane slip** and helps prevent an uncontrolled spin or overturn. Low-grip surfaces still affect tire grip naturally, but they do not activate a separate slide mode.

## 3D models and reproducible sources

The self-contained models are in `assets/models/`:

- `cars/car_pitanga.glb`, `car_facho.glb`, `car_serrano.glb`, and `car_baixio.glb` - selectable Kayque cars with embedded textures and separate wheel meshes
- `race_car.glb` - original procedural body, cockpit, wheel assemblies, and steering pivots, retained as a legacy fallback rather than a menu choice
- `driver_female.glb` - the seated waitress used in every car
- `driver_female_menu.glb` - the dedicated detailed static standing waitress used only by the racing-menu visualization
- `driver_female_story.glb` - the separate skinned Story Mode variant with the six-second `Invitation_Idle` loop and embedded 4/8-weight skinning
- `driver_male.glb` - legacy unused asset retained for provenance; it is not offered or instantiated as a driver option

The garage runtime texture is `assets/story/garage_invitation.png` (1280×720). Its editable six-layer Krita source is `docs/story/garage_invitation.kra`; the containing `docs/.gdignore` keeps the editable painting out of Godot imports and exports. See [`docs/story/README.md`](docs/story/README.md) for artwork provenance and regeneration notes.

![Current Serrano, natural Alpine terrain, and standing waitress menu](docs/model-previews.jpg)

This curated preview is not overwritten by temporary rebuilds; refresh it from accepted full-body and in-game renders whenever the models change.

Source, modification, and license details are in [`assets/models/LICENSES.md`](assets/models/LICENSES.md). The game needs none of the development inputs or Python packages below.

### Scenery assets

`assets/scenery/` contains 29 small curated CC0 GLBs for trees, plants, rocks, clouds, and start structures, plus their license and per-file provenance in [`assets/scenery/LICENSES.md`](assets/scenery/LICENSES.md). The complete source repository is not bundled. Rounded landforms, rolling terrain, biome coloring, and track-aware placement are original procedural game code. Props use their full transformed clearance radius, and scenery is rebuilt against the actual selected track when switching layouts.

### Rebuild the legacy race car

`tools/create_models.py` builds only the original procedural race car and also provides the shared modeling helpers used by the driver script. It does not overwrite the detailed drivers or the four selectable Kayque cars. Run with Blender 5.x from the repository root:

```bash
flatpak run --filesystem="$PWD" org.blender.Blender \
  --background --factory-startup --python-exit-code 1 \
  --python tools/create_models.py
godot --headless --path . --import
```

### Rebuild the detailed drivers

The stored driver assets have explicit, separate source profiles, but only the waitress is offered by the game. The male commands below rebuild the legacy unused asset; the female requires the exact user-supplied waitress VRM, which is not downloaded by the fetch script and cannot be replaced with another AvatarSample file. Install Pillow (`python3-pil` on Debian/Ubuntu) and Blender 5.x, place the reviewed waitress file at a local path, then run this full asset-rebuild pipeline from the repository root:

```bash
set -euo pipefail
build_dir="$(mktemp -d /tmp/basic-racer-driver-build.XXXXXX)"

# Fetch and verify the pinned CC0 inputs; this build uses HairSample_Male.
python3 tools/fetch_driver_sources.py --output "$build_dir"

# Supply the exact reviewed waitress VRM locally (adjust this path).
cp /path/to/user-supplied/7265091713522225902.vrm \
  "$build_dir/AvatarSample_B_Waitress.vrm"
printf '%s  %s\n' \
  '0feafc37e07d46b4aefdbb48241aa92352d5d36cc5ce8187f97212b0a35b5ad2' \
  "$build_dir/AvatarSample_B_Waitress.vrm" | sha256sum -c -

# Male: default CC0 HairSample behavior, made explicit here.
python3 tools/prepare_driver_textures.py \
  --vrm "$build_dir/HairSample_Male.vrm" \
  --output "$build_dir/male_textures" \
  --gender male --source-profile hairsample
flatpak run --filesystem="$PWD" --filesystem="$build_dir" \
  org.blender.Blender --background --factory-startup --python-exit-code 1 \
  --python tools/build_detailed_driver.py -- \
  --model "$build_dir/HairSample_Male.vrm" \
  --textures "$build_dir/male_textures" \
  --output "$build_dir/driver_male" \
  --gender male --source-profile hairsample

# Female: exact hash/license-checked waitress, with source colors preserved.
python3 tools/prepare_driver_textures.py \
  --vrm "$build_dir/AvatarSample_B_Waitress.vrm" \
  --output "$build_dir/female_textures" \
  --gender female --source-profile waitress
flatpak run --filesystem="$PWD" --filesystem="$build_dir" \
  org.blender.Blender --background --factory-startup --python-exit-code 1 \
  --python tools/build_detailed_driver.py -- \
  --model "$build_dir/AvatarSample_B_Waitress.vrm" \
  --textures "$build_dir/female_textures" \
  --output "$build_dir/driver_female" \
  --gender female --source-profile waitress

# Install only after both fresh outputs pass their explicit profile checks.
python3 tools/validate_driver_glb.py \
  --directory "$build_dir" --female-profile waitress
cp "$build_dir/driver_female.glb" assets/models/driver_female.glb
cp "$build_dir/driver_male.glb" assets/models/driver_male.glb
python3 tools/validate_driver_glb.py \
  --directory assets/models --female-profile waitress
godot --headless --path . --import
printf 'Editable Blender scenes and previews retained in %s\n' "$build_dir"
```

Each Blender run also saves an editable `.blend` and full-body/face verification renders beside its temporary GLB. The fetch script verifies the pinned CC0 inputs. Both waitress preparation and modeling independently check the exact source byte count, SHA-256, exporter, geometry, and embedded custom-license fields; waitress mode skips all hair/iris recoloring and retains full racing sleeves. The builder also supports rigs without distal `*_end` bones by using the current bone tail.

Always pass `--female-profile waitress` when validating the current assets. The validator's default female profile intentionally remains the legacy CC0 HairSample build, so the two licenses cannot be silently interchanged. A fresh build directory and `set -e` prevent failed builds from copying stale outputs. Triangle order and exported hashes can vary between Blender versions, so the validator checks GLB structure, embedded textures, exact source metadata, and geometry counts instead of requiring byte-identical output hashes.

### Rebuild the standing menu variant

The menu builder requires the same exact reviewed VRM and accepts only body/outfit subdivision level 2. It writes the GLB, editable Blender scenes, extracted source textures, and optional verification renders beside the chosen output base. The seated racing GLB is explicitly protected from accidental overwrite.

```bash
flatpak run --filesystem=/home/tobiashl/Downloads \
  --filesystem=/tmp/waitress-menu --filesystem="$PWD" \
  org.blender.Blender --background --factory-startup --python-exit-code 1 \
  --python tools/build_waitress_menu.py -- \
  --model /home/tobiashl/Downloads/7265091713522225902.vrm \
  --output /tmp/waitress-menu/driver_female_menu \
  --body-subdivision 2 --views full,body,face,side

python3 tools/validate_waitress_menu.py \
  --model /tmp/waitress-menu/driver_female_menu.glb
# Install only after validation succeeds:
cp /tmp/waitress-menu/driver_female_menu.glb assets/models/driver_female_menu.glb
godot --headless --path . --import
```

The validator traverses the actual scene graph and ancestor transforms, rejects unreferenced nodes/meshes and skins/animations, checks full-resolution embedded textures and metadata, verifies import fidelity/LOD settings, and pins the seated asset hash. The menu import uses uncompressed embedded textures with LOD generation disabled.

### Rebuild the story artwork and animation

`tools/paint_story_scene.py` records the original layered garage painting and runs inside Krita's Python/autorun environment, not with system Python. Its default outputs are the runtime PNG and the Godot-ignored editable KRA; `STORY_ART_OUTPUT`, `STORY_ART_KRA`, and `STORY_ART_STATUS` support isolated runs. See [`docs/story/README.md`](docs/story/README.md) for the layer and validation details.

The animation builder consumes the editable `_rigged.blend` produced by the standing-menu builder, not the static menu GLB. Adjust the temporary rig path to your local build, then run:

```bash
set -euo pipefail
build_dir="$(mktemp -d /tmp/basic-racer-story.XXXXXX)"
flatpak run --filesystem=/tmp/vrm-research/waitress-menu-v4 \
  --filesystem="$build_dir" --filesystem="$PWD:ro" \
  org.blender.Blender --background --factory-startup --python-exit-code 1 \
  --python tools/build_story_waitress.py -- \
  --model /tmp/vrm-research/waitress-menu-v4/driver_female_menu_rigged.blend \
  --reference "$PWD/assets/models/driver_female_menu.glb" \
  --output "$build_dir/driver_female_story"

# The builder validates the candidate before this explicit installation step.
cp "$build_dir/driver_female_story.glb" assets/models/driver_female_story.glb
godot --headless --path . --import
```

The builder protects both approved driver hashes and checks the exact 6-second loop, standing default pose, 333 bone TRS channels, quaternion continuity, normalized joint weights, and all seven subdivision influences (exported as Godot 8-weight data). The story import sidecar retains `animation/fps=24`, `animation/remove_immutable_tracks=false`, `meshes/generate_lods=false`, and `gltf/embedded_image_handling=3`. Camera fitting uses posed vertex bounds rather than the T-pose bind-mesh AABB.

## Run

From this directory (the import step is required after a clean checkout or any GLB replacement):

```bash
godot --headless --path . --import
godot --path .
```

## Controls

- **Z / C** in the menu: previous / next car (or click a car card)
- **1 / 2 / 3 / 4** in the menu: quick-start Alpine, Canyon, Rally, or Handling Lab with the selected car
- **W** or **Up arrow**: accelerate
- **S**, **Down arrow**, or **Space**: service brake / reverse
- **A, D** or **Left, Right arrows**: steer
- **R**: restart the race
- **Enter** (or the assigned **Advance dialogue** key): advance the visual novel or confirm its reward
- **Esc**: leave the story for the mode menu, or return from a race to the car/track menu

### Changing controls

Open **Controls** in the mode or racing menu to rebind each displayed key slot for acceleration, braking/reverse, steering, restart, and **Advance dialogue**. Click a key button and press its replacement; **Esc** cancels the pending change and always remains the fixed menu/back key. Duplicate assignments and modifier-only keys are rejected with an explanation. **Reset defaults** restores the complete default layout, including **Space** as the third brake/reverse key and **Enter** for dialogue.

Changes are applied to the InputMap and the story key hint immediately and are saved in `user://controls.cfg`. The **Show alternative storyline** checkbox is saved in the same file under `[story]`; it is off for new and legacy configs, and **Reset defaults** turns it off again. Configs from the removed Slide version migrate their two brake keys and former Slide key into three ordinary brake/reverse keys; new saves no longer contain a Slide action. When an older config already uses **Enter**, the new dialogue action selects a free fallback key instead of resetting the existing driving bindings.

Natural banks and the continuous terrain provide containment during low-grip driving and wall impacts without visible guardrails. Pass all three checkpoints and cross the checkered start/finish line to complete a lap.

## Driving test session

Run the deterministic 60 Hz regression suite with Python 3 and Godot 4.8:

```bash
python3 tests/run_driving_tests.py --mode quick
python3 tests/run_driving_tests.py --mode full
```

The full mode covers mode/story navigation, the visual-novel-to-Alpine flow, story clip/loop and posed-camera checks, 12 laps, 24 ramp cases, flat steering/braking maneuvers, input migration, containment, resets, and the Handling Lab's live steering/grip controls. Tests run sequentially with isolated save data. See [`tests/README.md`](tests/README.md) for handling-preset comparisons and rendered story captures, and [`docs/driving-validation.md`](docs/driving-validation.md) for measured before/after results.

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
