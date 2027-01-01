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
| `story` | Startup mode page, Racing navigation, 1280×720 Krita garage texture, exact garage/alpine/start sequence, direct checked-in GLB container/embedded-image validation, separate skinned story model, standing default, six-second/333-track clip, real bone reach and loop endpoints, constant unused-bone tracks, every-surface 4/8-weight strides/sums/bind indices, posed bounds, nine camera-envelope samples, smooth turntable transitions, no restart between garage lines, hidden pause/resume, non-garage pose hold, complete story-to-Alpine flow, session reward/replay, real Enter-key Continue/Replay/Back input, remappable Advance input, echo/shortcut suppression, preview shutdown, alternative image portrait excluded, unchanged static racing model/pedestal, layout fit, and zero best-time writes |
| `alternative-story` | Default-hidden Alternative Story button, real Controls checkbox toggling, persistent reload/restart, Reset defaults, hidden-button guards, three-button 1280×720 layout, exact canyon sequence, transparent user-selected image portrait in every step/reward, original 3D preview hidden and disabled, character restoration when switching variants, portrait alpha/layout checks, independent completion/replay state, Canyon Sprint reward, and zero best-time writes |
| `top-speed` | Stabilized top speed, limiter compliance, and distinct values for all four cars |
| `braking` | Straight lift-off versus service braking, full/light-steering A/B traveled-curvature and slip-headroom checks, positive-acceleration gating, power blend-out, reset full-throttle controls, and accelerate+brake versus matched coasting for every car |
| `flat` | Acceleration, braking, 20/30/40 m/s corners, 20/35/55% steering sweeps, stepped steering, braking-corner recovery, load/deceleration-assist telemetry, and normal slip/yaw limits for every car |
| `handling-steering` | Live 20–50°/0.5° steering slider plus independent 50–150%/5% front/rear maximum-tire-force sliders (100% default), full-precision legacy-default equality, exact axle force scaling and four-channel dynamic A/B response with unsaturated yaw and integrated motion, unchanged cornering stiffness, physics/visible-wheel angles, speed attenuation, value HUD, Resume button and Esc, moving-car position/timer/dynamics preservation, per-car session overrides, catalog Reset, direct same-car and cross-car normal-track isolation, 1280×720 layout fit, and fresh-session restoration |
| `handling*` | Arena surfaces, all cars, perimeter walls, reset, and asphalt-versus-ice braking, lift-off, and cornering dynamics |
| `ramps` | Two ramps × low/high/angled cases × four cars: takeoff, flight, landing, crossing, and containment |
| `containment` | Natural-bank impacts and terrain drops on all three race tracks |
| `reset` | Midair reset and twelve car/track/menu switching iterations |
| `laps` | Twelve deterministic car/track laps with transient records, speed envelope, road offset, hard-contact, and recovery checks |

Run the portrait source/segmentation binding unit tests separately (only Pillow is required):

```bash
python3 -m unittest discover -s tests -p 'test_*.py' -v
```

These tests cover matching retained RGB, mismatched retained RGB rejection, transparent-pixel handling, and dimension mismatch rejection. The preparation script also verifies the exact source JPEG hash before writing an asset.

A lap is rejected even if it finishes when it has a hard contact, needs recovery, or exceeds the speed/offset envelope. Do not tune solely for the shortest lap time.

## Rendered story captures

`tests/story_capture.gd` requires a display and captures the original garage at rest and maximum reach, a reimported close-up, garage line two, Alpine, start, reward, and the racing menu. It then captures the alternative-story checkbox in both states, the expanded three-choice mode menu, the image-portrait alternative garage/canyon/start/reward scenes with hidden-3D checks, the completed three-button menu, the live Handling Lab panel at 40° steering / 120% front grip / 80% rear grip, and the resumed lab HUD with all three values. It uses transient records and injects an isolated Controls file before startup; the XDG directories provide a second layer of protection for direct runs:

```bash
capture_dir="$(mktemp -d /tmp/racer-story-capture.XXXXXX)"
mkdir -p "$capture_dir"/{config,data,cache,out}
XDG_CONFIG_HOME="$capture_dir/config" \
XDG_DATA_HOME="$capture_dir/data" \
XDG_CACHE_HOME="$capture_dir/cache" \
STORY_CAPTURE_OUTPUT="$capture_dir/out" \
godot --path . --resolution 1280x720 --fixed-fps 60 \
  --script res://tests/story_capture.gd
```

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
