# Driving physics diagnosis and validation

## Scope

This report compares the driving baseline at commit `a81e39f` with the momentum/suspension rework and the current working tree. Track layouts, ramp dimensions, car models, driver models, and published top-speed presets were not changed to hide handling problems.

The deterministic driver is a regression instrument, not an optimal human driver. A shorter lap is accepted only when it also stays inside the speed, containment, contact, and recovery gates.

## Root causes and fixes

| Finding | Fix |
| --- | --- |
| Grounded motion rebuilt all velocity from scalar components. Contact flicker and compound slopes could therefore inject or remove large amounts of energy. Facho reached 63.845 m/s horizontally on Alpine despite a 46.29 m/s verified top speed. | Project the existing velocity onto the full-3D chassis axes, apply only longitudinal/lateral control deltas, and apply the downward contact impulse only while floor contact exists. |
| Coasting applied both the legacy `friction` branch and `rolling_resistance` in `_apply_drag()`, charging rolling deceleration twice. | Removed the obsolete branch/preset. Rolling and aerodynamic drag are now applied once for every throttle state. |
| Brake/reverse and Space shared one action, so ordinary corner braking could request a handbrake slide. The later dedicated Slide mode was also unreliable. | Removed the controlled-slide/handbrake layer entirely. S/Down/Space are ordinary brake/reverse keys, and accelerate+brake has no special handling effect. Previous two-brake-key plus Slide configs migrate to three ordinary brake keys. |
| Ramp end faces could replace the valid road normal, pitch the car down, and suppress or distort takeoff. | Treat slopes over 40° as walls, retain 0.50 m road snapping, and reject abrupt continuous-contact normal changes over 20°. Genuine new landings still accept their contact normal. |
| Takeoff did not consistently preserve the ramp tangent. | On an upward takeoff, derive vertical velocity from the last valid floor normal and existing horizontal momentum. |
| Landing impact used world Y only, and its speed penalty changed a scalar that the next tick overwrote. | Measure closing speed along the floor normal and apply the speed factor to tangential `velocity`, preserving normal impact response for the suspension. |
| Lift-off had only rolling/aerodynamic drag, while cornering under lift-off or braking kept fixed steering and tire response even as load and slip changed. | Add **2.2 m/s²** of surface-grip-limited engine braking and smoothly blend steering, tire-grip, and stiffness assistance while decelerating in a corner. Coasting uses 70% of the assistance and service braking 100%. Measured positive acceleration inhibits it, low-grip surfaces scale it down, and it blends out when power returns; top speed and the existing slip/yaw limits remain unchanged. |

## Measured track comparison

These are identical deterministic inputs before and after the momentum fixes. Speed is maximum horizontal speed; offset is maximum distance from the centerline.

| Car / track | Lap time before → after (s) | Max speed before → after (m/s) | Max offset before → after (m) | Max horizontal slip before → after |
| --- | ---: | ---: | ---: | ---: |
| Pitanga / Alpine | 54.600 → 55.117 | 33.494 → 33.619 | 5.507 → 4.116 | 12.769° → 9.322° |
| Pitanga / Canyon | 58.300 → 56.383 | 36.077 → 33.599 | 5.098 → 5.079 | 45.338° → 20.235° |
| Pitanga / Rally | 63.717 → 52.383 | 46.019 → 34.616 | 11.670 → 6.194 | 30.113° → 17.877° |
| Facho / Alpine | 61.017 → 50.517 | 63.845 → 36.975 | 19.700 → 3.362 | 45.417° → 13.595° |

Facho's Alpine hard-contact frames fell from **22 to 0**, and its airborne frames from **301 to 5**. Its extreme 229.8 km/h trace is gone; the verified top speed remains **166.605 km/h**.

After the moderate steering-lock increase described below, the final full validation completed all 12 car/track laps in **48.18–61.13 s**, with **0 hard-contact frames and 0 recoveries**. All 24 low/high/angled ramp cases passed, with measured flight times of approximately **0.33–0.68 s** and every car contained.

Horizontal slip is not the same as surface-plane slip on a banked road. For example, one Canyon sample measures 20.24° horizontally but approximately 18.10° in the road plane. The flat-ground tests provide the direct normal-cornering limit check; banked telemetry must be interpreted with the floor normal.

## Steering-angle adjustment

Every steering preset received a moderate **+0.04 rad** lock increase (approximately **7–8%**), without changing the speed-dependent steering attenuation, deceleration assistance, top speeds, or the existing **18° slip / 1.40 rad/s yaw** stability limits.

| Car | Previous lock (rad) | Current lock (rad) | Current lock (degrees) |
| --- | ---: | ---: | ---: |
| Pitanga | 0.52 | **0.56** | **32.1°** |
| Facho | 0.56 | **0.60** | **34.4°** |
| Serrano | 0.52 | **0.56** | **32.1°** |
| Baixio 28 | 0.58 | **0.62** | **35.5°** |

The legacy default and rally fallbacks in `scripts/car.gd` received the same +0.04 rad adjustment. The complete post-change suite passed **13/13 groups**, including all 72 flat maneuvers, 12 laps, 24 ramp cases, containment, and resets.

For manual comparison, the Handling Lab now provides a **session-only 20–50° steering slider** in its Esc menu. The slider uses 0.5° steps and stores independent values per car. In the lab, the same calculated angle drives the tire model and visible front wheels, including the existing speed attenuation and deceleration assistance. Reset restores the exact catalog default; Resume or Esc preserves the car's position, timer, speed, velocity, steering, yaw, and assistance state while the live menu is open. Normal tracks always restore catalog physics and their legacy visual steering angle. Overrides are not saved to disk, and the lab HUD displays current and default values for A/B testing.

## Axle grip-force controls

The Handling Lab also provides independent **Front grip** and **Rear grip** sliders. Each scales its axle's **maximum tire force** from **50–150%** in **5% steps**, with **100%** as the default. `_calculate_grip_limits()` applies the scales after the existing surface friction, load ratios, load sensitivity, and deceleration assistance; `_update_grounded_motion()` uses those limits for the actual front/rear force clamps. The sliders do **not** change `front_cornering_stiffness` or `rear_cornering_stiffness`. At 100/100 both multipliers are exactly 1.0, preserving the previous force calculation. The limits use `PackedFloat64Array`, not a 32-bit-component `Vector2`, and the regression checks exact equality with the legacy double-precision formula so the default cannot silently drift.

Steering and both grip values are stored per car for the current session only. **Reset all to defaults** restores catalog steering and 100/100 grip. Normal tracks leave test mode and restore catalog steering plus 100/100 grip; returning to the lab restores that car's session values. Resume does not reset the car and preserves its position, timer, speed, velocity, lateral speed, steering, yaw, and deceleration assistance. No override is written to disk.

The regression checks exact force scaling (front 120% = 1.2× and rear 80% = 0.8× within 0.0001), unchanged cornering stiffness, per-car isolation, direct same-car and cross-car normal-track restoration, reset/fresh-session behavior, and moving Resume. A full-precision in-tree dynamic probe saturates both axles while keeping yaw below the 1.4 rad/s clamp; front-only, rear-only, and combined settings each change lateral acceleration, yaw rate, lateral speed, and velocity. Respective baseline/front-120/rear-80/combined lateral acceleration is **10.095635 / 10.836703 / 9.381069 / 10.122137**, with yaw **1.028032 / 1.016412 / 1.016828 / 1.005208 rad/s**. The controls/story/alternative-story/handling groups all passed in the final **15/15-group** full run. The rendered capture produced **18 PNGs with 0 failures**; visual inspection confirmed all three sliders, labels, HUD values, and the 1280×720 layout.

## Flat-ground, braking, and input results

- All **72 flat maneuver summaries** passed in the no-slide focused run: acceleration, service braking, corners, nine steering sweeps, stepped steering, and braking-corner recovery for each of four cars.
- In the Pitanga 20 m/s / 20% steering sweep, final speed improved from **14.778 to 16.389 m/s** after removing duplicate rolling drag.
- The Baixio low-speed stepped-steering artifact improved from approximately **0.13 m/s final speed and 90° recorded slip** to **3.40 m/s and 5.64°**.
- All **20 braking/cornering cases** passed across the four cars. In all four matched comparisons, accelerate+brake produced the same position, velocity, and heading as coasting; no hidden slide shortcut remains.
- Top speeds remain unchanged: **Pitanga 151.755**, **Facho 166.605**, **Serrano 158.927**, and **Baixio 144.642 km/h**.
- Ten binding-migration cases and the remapping UI passed, including preservation of older driving bindings when Enter was already assigned or the stored Advance binding was malformed. The controls panel measures **874×705**, fitting the 1280×720 viewport, and neither the Slide action nor the SLIDE HUD is present.

## Lift-off and braking-corner A/B results

The braking harness now disables the new tuning for a matched baseline and re-enables it for the candidate, using identical initial conditions for every car. It measures horizontal speed and the curvature of the **traveled velocity path**, rather than treating chassis rotation alone as proof of better cornering.

- Straight-line lift-off deceleration is **3.89–4.11 m/s²**, versus **23.50–26.13 m/s²** for service braking: only **15.4–17.5%** of the braking deceleration.
- In the full-steering maneuver, traveled cornering curvature improves by **10.4–13.7%** on lift-off and **14.6–17.0%** under braking across the four cars.
- With a more representative 20% steering command, curvature improves by **14.4–15.5%** on lift-off and **14.2–16.5%** under braking. After the steering-lock increase, maximum slip is **12.21°** and maximum yaw is **0.796 rad/s**, retaining clear headroom below the unchanged 18° / 1.40 rad/s limits.
- Reset full-throttle position, velocity, and heading remain identical to the disabled-tuning control within **0.001**. After power is reapplied following assistance, the residual blend falls from **0.6615 to 0.0298** in 0.5 s. A simulated positive-acceleration tick also removes the assistance target, and accelerate+brake still exactly matches coasting.
- Matched 0.4 s Handling Lab checks confirm that lift-off speed loss remains below **45%** of service-braking speed loss on both asphalt and ice. On ice, the car slows from **13.876 to 12.967 m/s** while coasting, compared with **13.876 to 11.529 m/s** under braking.

## Controlled-slide removal

The unreliable controlled slide was removed rather than retuned. The current car has no handbrake state, Slide input action, handbrake drag, rear-grip multiplier, rear-wheel lock, slide-specific yaw/slip limit, or SLIDE HUD indicator. Normal tire slip and low-grip surface behavior remain part of the vehicle physics, with the ordinary 18° stability-assistance limit.

## Approaches rejected by measurements

- Full-3D projection without momentum-preserving delta updates could not climb reliably.
- A post-move speed clamp masked spikes instead of fixing their cause.
- Disabling floor snap globally caused roughly 1,000 airborne frames per lap and a Facho Rally failure; the final fix keeps road snapping and filters only invalid contact-normal transitions.
- Moving slip correction after velocity reconstruction did not improve the candidate and was reverted.
- A deceleration-specific front-load cap reduced rear-axle saturation in long maneuvers but lost too much front-axle response in the short turn-in A/B test; it was reverted rather than accepted on a single metric.
- Track widths, ramp heights, and layout geometry were not changed to make the tests pass.

## Reproduce

```bash
python3 tests/run_driving_tests.py --mode quick
python3 tests/run_driving_tests.py --mode full --telemetry --output /tmp/racer-final
```

The final combined validation passed **15/15 groups**, including all **11 quick groups**, the original and alternative story flows, the live steering/grip-control group, and real keyboard input checks. All 12 laps completed in **48.18–61.13 s** with **0 hard-contact frames and 0 recoveries**; all 24 ramp cases passed. At the default 100/100 grip, all **72 flat summaries and all 12 lap summaries exactly match** the pre-grip baseline, confirming no default-physics drift. The moving-car Resume regression also passed. See [`tests/README.md`](../tests/README.md) for subset runs, handling overrides, telemetry comparison, and the manual Handling Lab follow-up. Headless regression tests do not replace a manual feel check, and the custom tire/suspension model remains an arcade approximation rather than a full rigid-body simulation.
