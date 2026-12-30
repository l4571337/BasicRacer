# Basic Racer

A comic-style arcade racer made with Godot 4.8 and GDScript. It uses generated meshes and primitive shapes, so there are no external asset dependencies.

## Tracks

Choose one of three elevated tracks in the start menu:

1. **Alpine Ring** - about 879 m, flowing alpine roads, pine forests, and a detailed race car
2. **Canyon Sprint** - about 948 m, technical desert roads, cacti, rock formations, and a detailed race car
3. **Rally Valley** - about 834 m, loose dirt, jumps, forest scenery, and a separate rally car

The layouts are designed for laps of roughly one minute, depending on driving style. They include real elevation, sloped collision surfaces, and embankments. Continuous two-tone guardrails with full-height collision line both sides of every track, preventing the car from driving off the elevated layout.

Slope-aware handling preserves momentum on hills and lets gravity assist downhill acceleration instead of artificially slowing the car.

Use the mouse, arrow keys and **Enter**, or press **1**, **2**, or **3** for quick track selection.

## Driver avatars

The start menu includes male and female anime-style driver portraits in portrait-only circular buttons; border color and thickness show the selection. Both characters are explicitly adults (**21+**) and wear sporty, fitted but non-explicit racing outfits. Click a portrait or press **Q** / **E** to change the selected driver. The choice is reflected by the visible 3D driver in either car and is retained while switching tracks during the same session.

## Cars

- **Race car:** low nose, front and rear wings, side pods, cockpit and halo, mirrors, and detailed rims
- **Rally car:** taller body, large tires, roof light pod, bull bar, mudflaps, and a rear-mounted spare wheel

The rally car has different handling and retains more grip on loose surfaces. Rally Valley also has a loose dirt surface and rolling resistance. Forward top speed is approximately **173 km/h** for the race car and **144 km/h** for the rally car. Above **24 m/s**, progressive steering assistance keeps fast corners controllable; normal-speed and handbrake steering are unchanged.

## Timer and best times

The HUD shows the current lap time, last lap, and best lap. Completing a lap records its time. The start menu lists the **five best times for each track**, saved automatically in `user://best_times.cfg`.

The elevated track set uses a new best-time table, so records from the old layouts are not mixed in. Restarting with **R** resets the current timer without recording the incomplete lap. Opening the track menu stops the timer; choosing a track starts a fresh one.

## Drifting

Hold **accelerate and brake together** to pull the handbrake. You can use **Space** as the brake, including **W + Space** for drifting. The car keeps its momentum with reduced tire grip, allowing it to slide while you steer. Release the handbrake to regain grip. A **DRIFT!** indicator appears when the car is actually sliding.

## Run

From this directory:

```bash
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
godot --headless --path . --export-release "Linux" "build/linux/basic-racer.x86_64"
```
