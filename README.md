# Basic Racer

A comic-style arcade racer made with Godot 4.8 and GDScript. It uses generated meshes and primitive shapes, so there are no external asset dependencies.

## Tracks

Choose one of three elevated tracks in the start menu:

1. **Alpine Ring** - about 879 m, flowing alpine roads, pine forests, and a detailed race car
2. **Canyon Sprint** - about 948 m, technical desert roads, cacti, rock formations, and a detailed race car
3. **Rally Valley** - about 834 m, loose dirt, jumps, forest scenery, and a separate rally car

The layouts are designed for laps of roughly one minute, depending on driving style. They include real elevation, sloped collision surfaces, and embankments.

Use the mouse, arrow keys and **Enter**, or press **1**, **2**, or **3** for quick selection.

## Cars

- **Race car:** low nose, front and rear wings, side pods, cockpit and halo, mirrors, and detailed rims
- **Rally car:** taller body, large tires, roof light pod, bull bar, mudflaps, and a rear-mounted spare wheel

The rally car has different handling, with more offroad speed and grip. Rally Valley also has a loose dirt surface and rolling resistance.

## Timer and best times

The HUD shows the current lap time, last lap, and best lap. Completing a lap records its time. The start menu lists the **five best times for each track**, saved automatically in `user://best_times.cfg`.

The elevated track set uses a new best-time table, so records from the old layouts are not mixed in. Restarting with **R** resets the current timer without recording the incomplete lap. Opening the track menu stops the timer; choosing a track starts a fresh one.

## Drifting

Hold **accelerate and brake together** to pull the handbrake. The car keeps its momentum with reduced tire grip, allowing it to slide while you steer. Release the handbrake to regain grip. A **DRIFT!** indicator appears when the car is actually sliding.

## Run

From this directory:

```bash
godot --path .
```

## Controls

- **W** or **Up arrow**: accelerate
- **S** or **Down arrow**: brake / reverse
- **W + S** or **Up + Down**: handbrake drift
- **A, D** or **Left, Right arrows**: steer
- **R**: restart the race
- **Esc**: return to track selection

Stay on the track. Driving on grass slows the race car, while the rally car retains more speed offroad. Pass all three checkpoints and cross the checkered start/finish line to complete a lap.

## Native Linux build

A standalone build is generated at:

```text
build/linux/basic-racer.x86_64
```

Rebuild it with:

```bash
godot --headless --path . --export-release "Linux" "build/linux/basic-racer.x86_64"
```
