# Driving test session

The driving tests use Godot's deterministic 60 Hz physics mode and run **sequentially**. Python 3 and Godot 4.8 are required; no Python packages are needed.

```bash
# Fast maneuver, input, top-speed, slide, and Handling Lab checks
python3 tests/run_driving_tests.py --mode quick

# Everything, including 12 laps, 24 ramp cases, containment, and resets
python3 tests/run_driving_tests.py --mode full

# List groups or run a subset
python3 tests/run_driving_tests.py --list
python3 tests/run_driving_tests.py --only flat,slide,ramps
```

Use `--godot /path/to/godot` if `godot` is not on `PATH`. Logs and telemetry default to `/tmp/basic-racer-driving-tests`; choose another directory with `--output /tmp/my-run`. Add `--telemetry` to retain per-frame JSONL instead of summary records only.

Every group receives separate `XDG_CONFIG_HOME` and `XDG_DATA_HOME` directories. Lap records use transient `BestTimes` objects. The tests do not read or overwrite the player's real best times or controls.

## Test groups

| Group | Coverage |
| --- | --- |
| `controls` | Fresh/default/custom legacy bindings, new-format round trip, malformed/duplicate fallback, remapping UI, live InputMap/HUD updates, 1280×720 fit |
| `top-speed` | Stabilized top speed, limiter compliance, and distinct values for all four cars |
| `slide` | Straight service braking, normal cornering, service braking while cornering, dedicated slide, accelerate+slide, legacy accelerate+brake, and recovery |
| `flat` | Acceleration, braking, 20/30/40 m/s corners, 20/35/55% steering sweeps, stepped steering, controlled slide, and recovery for every car |
| `handling*` | Arena surfaces, all cars, perimeter walls, reset, and asphalt-versus-ice dynamics |
| `ramps` | Two ramps × low/high/angled cases × four cars: takeoff, flight, landing, crossing, and containment |
| `containment` | Natural-bank impacts and terrain drops on all three race tracks |
| `reset` | Midair reset and twelve car/track/menu switching iterations |
| `laps` | Twelve deterministic car/track laps with transient records, speed envelope, road offset, hard-contact, recovery, and service-brake/slide checks |

A lap is rejected even if it finishes when it has a hard contact, needs recovery, exceeds the speed/offset envelope, or activates a slide from ordinary service braking. Do not tune solely for the shortest lap time.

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

`max_slip` in track telemetry is the **horizontal** chassis/velocity angle. On a banked road it can exceed the surface-plane slip limit even when the tire model is within its intended limit. Flat-ground slip and slide gates therefore provide the direct 18°/10° handling checks; banked-lap review must consider the road normal as well.

These are deterministic regression tests, not a substitute for a manual feel check. After a tuning change, also drive the Handling Lab and each jump at low and high speed.
