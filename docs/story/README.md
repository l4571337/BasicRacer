# Story garage artwork and animation

## Files

- Runtime background: `assets/story/garage_invitation.png` — 1280×720 RGBA, 167,898 bytes
- Editable Krita source: `docs/story/garage_invitation.kra` — 1,113,685 bytes
- Story character: `assets/models/driver_female_story.glb` — separate skinned export, not a replacement for the racing-menu or seated models

The directory containing this README is covered by `docs/.gdignore`, so the editable KRA and these notes are not imported or exported by Godot. Only the flattened PNG is a runtime resource.

## Original artwork

The garage is original procedural comic-style linework and color created for Basic Racer. It uses no third-party image assets. Mina is not painted into the background; the game renders the existing licensed 3D character over it. Character provenance and the custom VRoid terms remain in `assets/models/LICENSES.md`.

The KRA contains six named paint layers:

1. `01 Wall and floor`
2. `02 Alpine window`
3. `03 Pegboard and tools`
4. `04 Workbench`
5. `05 Invitation and helmet`
6. `06 Comic ink and light`

The composition reserves `x=810..1230`, `y=108..638` for the live character. The dialogue panel occupies approximately `y=470..696`; the invitation and helmet remain above it on the left. The note reads **ALPINE RING / ONE CLEAN RUN**, matching the first two story lines.

`tools/paint_story_scene.py` is the reproducible painting source. It runs inside Krita's Python/autorun environment with PyKrita and PyQt5, not with system Python. Default outputs are the two paths above. `STORY_ART_OUTPUT`, `STORY_ART_KRA`, and `STORY_ART_STATUS` override them for isolated tests.

The tested automation method uses an isolated XDG profile, a `Krita/PythonPlugin` service desktop file, a plugin under `$XDG_DATA_HOME/krita/pykrita/`, and `[python] enable_<plugin>=true` in `$XDG_CONFIG_HOME/kritarc`. Krita 5.3.5 does **not** support a `--script` command-line option. The plugin calls `main()` through a `QTimer`; it must not call `document.waitForDone()` in that autorun because doing so blocked the save test.

## Artwork validation

The accepted Krita 5.3.5 run used an isolated profile and produced:

- A valid 1280×720 PNG and a valid KRA ZIP with all six named layers.
- A KRA `mergedimage.png` matching the runtime composite with a maximum 1/255 channel difference and mean absolute RGB difference below 0.00003 on the 0–255 scale.
- No changes to the user's normal Krita profile, recent files, or resources.

SHA-256:

```text
28f2bcbf7737b6c3e30fb35a0e2bf53d293e26c2b86a1d4a02b68ad7d7528e9e  assets/story/garage_invitation.png
7089ada6abd2d10ddc07b78045dbd94e393b7391f34cccfae940912de04f1bb4  docs/story/garage_invitation.kra
d93f632b2f3ca3ff51f0340e5dc7e55ffbaf89aa8431135cc51d6d395a2bfba5  assets/models/driver_female_story.glb
```

## Story character motion

`tools/build_story_waitress.py` builds the character from the editable standing `_rigged.blend` produced by `tools/build_waitress_menu.py`. The approved static menu and seated GLBs are hash-protected and are never overwritten.

The resulting `Invitation_Idle` clip is exactly 6 seconds at 24 fps (frames 1–145, with frame 145 closing the loop). It contains 333 channels for all 111 bones, subtle spine/head movement, and a 0.205 m right-hand reach. The wrist follows the forearm without an extra twist. The raw imported default is the approved standing pose, not the source T-pose.

Body subdivision reaches seven influences on some vertices. The export preserves them through `JOINTS_0/1` and `WEIGHTS_0/1`; Godot imports Body with 8-weight skinning. Face and Hair keep four or fewer. The builder checks weight sums, joint indices, standing defaults, constant unused-bone tracks, quaternion continuity, adjacent-frame pops, and loop-boundary velocity. Eight-weight import is verified for the game's Godot 4.8 Compatibility path; other viewers may truncate influences. This body-only export applies subdivision and does not retain facial morph targets, so a later facial-animation requirement needs a different export path.

The raw glTF/Godot import reports `loop=0`; glTF does not supply the desired runtime loop policy. `DriverPreview._setup_story_animation()` explicitly sets `Animation.LOOP_LINEAR`, and the story test verifies it. Any other consumer must configure looping itself.

Story Mode plays the clip only on the two garage lines. Advancing between those lines does not restart it. Alpine, start, and reward hold frame zero with the existing gentle turntable. Scene changes rebase and blend the turntable angle to avoid snaps, with a per-frame continuity regression check. Hidden previews pause rendering and animation. Racing Mode continues to use the original static `driver_female_menu.glb`, pedestal, and turntable.

Camera fitting uses actual posed vertex bounds at rest and maximum reach with a safety margin, not the T-pose bind-mesh AABB. The story regression test samples nine times across the clip and checks both envelope containment and projection through the real preview camera:

```bash
python3 tests/run_driving_tests.py --only story
```

Rendered captures, including a close-up of the reimported reach pose, are documented in `tests/README.md`.

## Alternative storyline

The optional **Canyon Challenge** reuses the approved garage PNG and `driver_female_story.glb` without modifying either asset. Its first two garage lines use the same invitation-loop and camera rules; later lines hold the standing pose against a procedural comic-canyon backdrop and start gate. The alternative has independent session completion and offers Canyon Sprint instead of Alpine Ring.

Its separate mode-menu button is hidden by default. **Controls → Show alternative storyline** reveals or hides the button and saves the preference as `show_alternative` in the `[story]` section of `user://controls.cfg`. Reset defaults hides it again. The original story remains visible and unchanged.

## Final validation

After the final review fixes, the combined full suite passed **15/15 groups**, including all **11 quick groups**. All 12 telemetry laps completed in **48.18–61.13 seconds**, with **0 hard-contact frames** and **0 recoveries**; all **24 ramp cases** passed. Original story, alternative story, and steering checks reported zero failures. All 18 rendered PNG captures passed, the racing-menu capture remained pixel-identical, and direct-run sentinel Controls data remained unchanged. Independent story and steering reviews found no remaining blocking issues.
