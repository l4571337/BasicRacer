# Basic Racer

A tiny arcade racer made with Godot 4.8 and GDScript. It uses generated meshes and primitive shapes, so there are no external asset dependencies.

## Tracks

Choose one of three tracks in the start menu:

1. **Oval** - easy, wide sweeping turns
2. **Tri-Oval** - medium, three flowing corners
3. **S-Circuit** - hard, linked S-bends

Use the mouse, arrow keys and **Enter**, or press **1**, **2**, or **3** for quick selection.

## Timer and best times

The HUD shows the current lap time, last lap, and best lap. Completing a lap records its time. The start menu lists the **five best times for each track**, saved automatically in `user://best_times.cfg`.

Restarting with **R** resets the current timer without recording the incomplete lap. Opening the track menu stops the timer; choosing a track starts a fresh one.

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

Stay on the gray track. Driving on grass slows the car. Pass all three checkpoints and cross the checkered start/finish line to complete a lap.

## Native Linux build

A standalone build is generated at:

```text
build/linux/basic-racer.x86_64
```

Rebuild it with:

```bash
godot --headless --path . --export-release "Linux" "build/linux/basic-racer.x86_64"
```
