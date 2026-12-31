# Driving test session

The driving and menu tests use Godot's deterministic 60 Hz mode and run **sequentially**. Python 3 and Godot 4.8 are required; no Python packages are needed.

The game has no handbrake or controlled-slide action. **Space is a normal brake/reverse key**, and the braking tests verify that accelerate+brake behaves exactly like coasting rather than activating a hidden handling mode.

```bash
# Fast menu, story, maneuver, input, top-speed, braking, and Handling Lab checks
python3 tests/run_driving_tests.py --mode quick

# Everything, including 12 laps, 24 ramp cases, containment, and resets
python3 tests/run_driving_tests.py --mode full

# List groups or run a subset
python3 tests/run_driving_tests.py --list
python3 tests/run_driving_tests.py --only flat,braking,ramps
```

Use `--godot /path/to/godot` if `godot` is not on `PATH`. Logs and telemetry default to `/tmp/basic-racer-driving-tests`; choose another directory with `--output /tmp/my-run`. Add `--telemetry` to retain per-frame JSONL instead of summary records only.

Every group receives separate `XDG_CONFIG_HOME` and `XDG_DATA_HOME` directories. Lap records use transient `BestTimes` objects. The tests do not read or overwrite the player's real best times or controls.

## Test groups

| Group | Coverage |
| --- | --- |
| `controls` | Fresh/default/custom legacy bindings, migration from the removed Slide format, Advance-key conflict/malformed fallback, new-format round trip, malformed/duplicate fallback, remapping UI, live InputMap/HUD updates, Slide-action/HUD removal, and 1280×720 fit |
| `story` | Startup mode page, Racing navigation, illustrated scenes and live waitress preview, complete story-to-Alpine flow, session reward/replay, real Enter-key Continue/Replay/Back input, remappable Advance input, echo/shortcut suppression, preview shutdown, layout fit, and zero best-time writes |
| `top-speed` | Stabilized top speed, limiter compliance, and distinct values for all four cars |
| `braking` | Straight service braking, normal cornering, service braking while cornering, and accelerate+brake versus a matched coasting control for every car |
| `flat` | Acceleration, braking, 20/30/40 m/s corners, 20/35/55% steering sweeps, stepped steering, braking-corner recovery, and normal slip/yaw limits for every car |
| `handling*` | Arena surfaces, all cars, perimeter walls, reset, and asphalt-versus-ice dynamics |
| `ramps` | Two ramps × low/high/angled cases × four cars: takeoff, flight, landing, crossing, and containment |
| `containment` | Natural-bank impacts and terrain drops on all three race tracks |
| `reset` | Midair reset and twelve car/track/menu switching iterations |
| `laps` | Twelve deterministic car/track laps with transient records, speed envelope, road offset, hard-contact, and recovery checks |

A lap is rejected even if it finishes when it has a hard contact, needs recovery, or exceeds the speed/offset envelope. Do not tune solely for the shortest lap time.

## Compare handling presets

The flat harness accepts a JSON object of `RacerCar` property overrides through `HANDLING_OVERRIDES`. Change one related group at a time and use a different output directory for every run:

```bash
# Baseline
python3 tests/run_driving_tests.py --only flat --telemetry --output /tmp/racer-base

# Example: compare a rear-stiffness experiment
HANDLING_OVERRIDES='{"rear_cornering_stiffness":34.0}' \
  python3 tests/run_driving_tests.py --only flat --telemetry --output /tmp/racer-tuning-a

# Compare final speed, slip, yaw, and other available summary metrics
python3 tests/compare_telemetry.py \
  /tmp/racer-base/flat.jsonl /tmp/racer-tuning-a/flat.jsonl \
  --scenario sweep_30 \
  --metric final_speed --metric max_slip --metric max_yaw
```

Unknown properties and invalid JSON fail the run. Overrides apply to the flat maneuver harness; after choosing a preset, update `scripts/car_catalog.gd` and run the complete suite to check slopes, jumps, containment, and every car.

`max_slip` in track telemetry is the **horizontal** chassis/velocity angle. On a banked road it can exceed the surface-plane slip limit even when the tire model is within its intended limit. Flat-ground braking and cornering gates provide the direct 18° normal-handling check; banked-lap review must consider the road normal as well. Natural tire slip on low-grip surfaces remains part of the physics, but there is no player-triggered slide mode.

These are deterministic regression tests, not a substitute for a manual feel check. After a tuning change, also drive the Handling Lab and each jump at low and high speed.
