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

## Measured track comparison

These are identical deterministic inputs before and after the momentum fixes. Speed is maximum horizontal speed; offset is maximum distance from the centerline.

| Car / track | Lap time before → after (s) | Max speed before → after (m/s) | Max offset before → after (m) | Max horizontal slip before → after |
| --- | ---: | ---: | ---: | ---: |
| Pitanga / Alpine | 54.600 → 55.117 | 33.494 → 33.619 | 5.507 → 4.116 | 12.769° → 9.322° |
| Pitanga / Canyon | 58.300 → 56.383 | 36.077 → 33.599 | 5.098 → 5.079 | 45.338° → 20.235° |
| Pitanga / Rally | 63.717 → 52.383 | 46.019 → 34.616 | 11.670 → 6.194 | 30.113° → 17.877° |
| Facho / Alpine | 61.017 → 50.517 | 63.845 → 36.975 | 19.700 → 3.362 | 45.417° → 13.595° |

Facho's Alpine hard-contact frames fell from **22 to 0**, and its airborne frames from **301 to 5**. Its extreme 229.8 km/h trace is gone; the verified top speed remains **166.605 km/h**.

The current full validation completed all 12 car/track laps in **49.17–61.37 s**, with **0 hard-contact frames and 0 recoveries**. All 24 low/high/angled ramp cases passed, with measured flight times of approximately **0.42–0.70 s** and every car contained.

Horizontal slip is not the same as surface-plane slip on a banked road. For example, one Canyon sample measures 20.24° horizontally but approximately 18.10° in the road plane. The flat-ground tests provide the direct normal-cornering limit check; banked telemetry must be interpreted with the floor normal.

## Flat-ground, braking, and input results

- All **72 flat maneuver summaries** passed in the no-slide focused run: acceleration, service braking, corners, nine steering sweeps, stepped steering, and braking-corner recovery for each of four cars.
- In the Pitanga 20 m/s / 20% steering sweep, final speed improved from **14.778 to 16.389 m/s** after removing duplicate rolling drag.
- The Baixio low-speed stepped-steering artifact improved from approximately **0.13 m/s final speed and 90° recorded slip** to **3.40 m/s and 5.64°**.
- All **20 braking/cornering cases** passed across the four cars. In all four matched comparisons, accelerate+brake produced the same position, velocity, and heading as coasting; no hidden slide shortcut remains.
- Top speeds remain unchanged: **Pitanga 151.755**, **Facho 166.605**, **Serrano 158.927**, and **Baixio 144.642 km/h**.
- Ten binding-migration cases and the remapping UI passed, including preservation of older driving bindings when Enter was already assigned or the stored Advance binding was malformed. The controls panel measures **874×634**, fitting the 1280×720 viewport, and neither the Slide action nor the SLIDE HUD is present.

## Controlled-slide removal

The unreliable controlled slide was removed rather than retuned. The current car has no handbrake state, Slide input action, handbrake drag, rear-grip multiplier, rear-wheel lock, slide-specific yaw/slip limit, or SLIDE HUD indicator. Normal tire slip and low-grip surface behavior remain part of the vehicle physics, with the ordinary 18° stability-assistance limit.

## Approaches rejected by measurements

- Full-3D projection without momentum-preserving delta updates could not climb reliably.
- A post-move speed clamp masked spikes instead of fixing their cause.
- Disabling floor snap globally caused roughly 1,000 airborne frames per lap and a Facho Rally failure; the final fix keeps road snapping and filters only invalid contact-normal transitions.
- Moving slip correction after velocity reconstruction did not improve the candidate and was reverted.
- Track widths, ramp heights, and layout geometry were not changed to make the tests pass.

## Reproduce

```bash
python3 tests/run_driving_tests.py --mode quick
python3 tests/run_driving_tests.py --mode full --telemetry --output /tmp/racer-final
```

The current validation passed **9/9 quick groups** and **13/13 full groups**, including the complete mode/story flow and real keyboard input checks. See [`tests/README.md`](../tests/README.md) for subset runs, handling overrides, telemetry comparison, and the manual Handling Lab follow-up. Headless regression tests do not replace a manual feel check, and the custom tire/suspension model remains an arcade approximation rather than a full rigid-body simulation.
