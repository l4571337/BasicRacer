# Driving physics diagnosis and validation

## Scope

This report compares the driving baseline at commit `a81e39f` with the reworked working tree. Track layouts, ramp dimensions, car models, driver models, and published top-speed presets were not changed to hide handling problems.

The deterministic driver is a regression instrument, not an optimal human driver. A shorter lap is accepted only when it also stays inside the speed, containment, contact, recovery, and input-behavior gates.

## Root causes and fixes

| Finding | Fix |
| --- | --- |
| Grounded motion rebuilt all velocity from scalar components. Contact flicker and compound slopes could therefore inject or remove large amounts of energy. Facho reached 63.845 m/s horizontally on Alpine despite a 46.29 m/s verified top speed. | Project the existing velocity onto the full-3D chassis axes, apply only longitudinal/lateral control deltas, and apply the downward contact impulse only while floor contact exists. |
| Coasting applied both the legacy `friction` branch and `rolling_resistance` in `_apply_drag()`, charging rolling deceleration twice. | Removed the obsolete branch/preset. Rolling and aerodynamic drag are now applied once for every throttle state. |
| Brake/reverse and Space shared one action, so ordinary corner braking could request a handbrake slide. | Added a dedicated remappable `slide` action on Space. S/Down remains service brake/reverse; accelerate+brake remains as a legacy shortcut. Legacy three-slot brake configs migrate their third key to Slide. |
| Ramp end faces could replace the valid road normal, pitch the car down, and suppress or distort takeoff. | Treat slopes over 40° as walls, retain 0.50 m road snapping, and reject abrupt continuous-contact normal changes over 20°. Genuine new landings still accept their contact normal. |
| Takeoff did not consistently preserve the ramp tangent. | On an upward takeoff, derive vertical velocity from the last valid floor normal and existing horizontal momentum. |
| Landing impact used world Y only, and its speed penalty changed a scalar that the next tick overwrote. | Measure closing speed along the floor normal and apply the speed factor to tangential `velocity`, preserving normal impact response for the suspension. |

## Measured track comparison

These are identical deterministic inputs before and after. Speed is maximum horizontal speed; offset is maximum distance from the centerline.

| Car / track | Lap time before → after (s) | Max speed before → after (m/s) | Max offset before → after (m) | Max horizontal slip before → after |
| --- | ---: | ---: | ---: | ---: |
| Pitanga / Alpine | 54.600 → 55.117 | 33.494 → 33.619 | 5.507 → 4.116 | 12.769° → 9.322° |
| Pitanga / Canyon | 58.300 → 56.383 | 36.077 → 33.599 | 5.098 → 5.079 | 45.338° → 20.235° |
| Pitanga / Rally | 63.717 → 52.383 | 46.019 → 34.616 | 11.670 → 6.194 | 30.113° → 17.877° |
| Facho / Alpine | 61.017 → 50.517 | 63.845 → 36.975 | 19.700 → 3.362 | 45.417° → 13.595° |

Facho's Alpine hard-contact frames fell from **22 to 0**, and its airborne frames from **301 to 5**. Its extreme 229.8 km/h trace is gone; the verified top speed remains **166.605 km/h**.

All final 12 car/track laps completed in **49.17–61.37 s**, with **0 hard-contact frames and 0 recoveries**. All 24 low/high/angled ramp cases passed, with measured flight times of approximately **0.42–0.70 s** and every car contained.

Horizontal slip is not the same as surface-plane slip on a banked road. For example, one final Canyon sample measures 20.24° horizontally but approximately 18.10° in the road plane. The flat-ground tests provide the direct normal/slide limit checks; banked telemetry must be interpreted with the floor normal.

## Flat-ground and input results

- All **72 flat maneuver summaries** passed: acceleration, service braking, corners, nine steering sweeps, stepped steering, slide, and recovery for each of four cars.
- In the Pitanga 20 m/s / 20% steering sweep, final speed improved from **14.778 to 16.389 m/s** after removing duplicate rolling drag.
- The Baixio low-speed stepped-steering artifact improved from approximately **0.13 m/s final speed and 90° recorded slip** to **3.40 m/s and 5.64°**.
- All **24 expanded slide/service-input cases** passed. Ordinary service braking while cornering has zero handbrake frames; intentional slides remain within the 10.5° test tolerance and 0.80 yaw-rate gate, then recover.
- Top speeds are unchanged: **Pitanga 151.755**, **Facho 166.605**, **Serrano 158.927**, and **Baixio 144.642 km/h**.
- Six binding-migration cases and the remapping UI passed. The controls panel measures **874×634**, fitting the 1280×720 viewport.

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

The final run passed **12/12 test groups**. See [`tests/README.md`](../tests/README.md) for subset runs, handling overrides, telemetry comparison, and the manual Handling Lab follow-up. Headless regression tests do not replace a manual feel check, and the custom tire/suspension model remains an arcade approximation rather than a full rigid-body simulation.
