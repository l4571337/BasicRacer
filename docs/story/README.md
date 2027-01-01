# Story garage artwork and animation

## Files

- Runtime background: `assets/story/garage_invitation.png` — 1280×720 RGBA, 167,898 bytes
- Editable Krita source: `docs/story/garage_invitation.kra` — 1,113,685 bytes
- Original-story character: `assets/models/driver_female_story.glb` — separate skinned export, not a replacement for the racing-menu or seated models
- Alternative-story character: `assets/story/alternative_driver.png` — 332×400 RGBA transparent bust, 205,450 bytes
- Alternative portrait preparation: `tools/prepare_alternative_driver.py` — hash-checks the selected source and trims/fades the human-segmentation result

The directory containing this README is covered by `docs/.gdignore`, so the editable KRA and these notes are not imported or exported by Godot. Only the flattened PNG is a runtime resource.

## Original artwork

The garage is original procedural comic-style linework and color created for Basic Racer. It uses no third-party image assets. Mina is not painted into the background; the original story renders the existing licensed 3D character over it, while the alternative story overlays its separate transparent image bust. Original-character provenance and the custom VRoid terms remain in `assets/models/LICENSES.md`; the alternative image source is documented below.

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

## Original-story character motion

`tools/build_story_waitress.py` builds the character from the editable standing `_rigged.blend` produced by `tools/build_waitress_menu.py`. The approved static menu and seated GLBs are hash-protected and are never overwritten.

The resulting `Invitation_Idle` clip is exactly 6 seconds at 24 fps (frames 1–145, with frame 145 closing the loop). It contains 333 channels for all 111 bones, subtle spine/head movement, and a 0.205 m right-hand reach. The wrist follows the forearm without an extra twist. The raw imported default is the approved standing pose, not the source T-pose.

Body subdivision reaches seven influences on some vertices. The export preserves them through `JOINTS_0/1` and `WEIGHTS_0/1`; Godot imports Body with 8-weight skinning. Face and Hair keep four or fewer. The builder checks weight sums, joint indices, standing defaults, constant unused-bone tracks, quaternion continuity, adjacent-frame pops, and loop-boundary velocity. Eight-weight import is verified for the game's Godot 4.8 Compatibility path; other viewers may truncate influences. This body-only export applies subdivision and does not retain facial morph targets, so a later facial-animation requirement needs a different export path.

The raw glTF/Godot import reports `loop=0`; glTF does not supply the desired runtime loop policy. `DriverPreview._setup_story_animation()` explicitly sets `Animation.LOOP_LINEAR`, and the story test verifies it. Any other consumer must configure looping itself.

The original Story Mode plays the clip only on the two garage lines. Advancing between those lines does not restart it. Alpine, start, and reward hold frame zero with the existing gentle turntable. Scene changes rebase and blend the turntable angle to avoid snaps, with a per-frame continuity regression check. Hidden previews pause rendering and animation. Racing Mode continues to use the original static `driver_female_menu.glb`, pedestal, and turntable.

Camera fitting uses actual posed vertex bounds at rest and maximum reach with a safety margin, not the T-pose bind-mesh AABB. The story regression test samples nine times across the clip and checks both envelope containment and projection through the real preview camera:

```bash
python3 tests/run_driving_tests.py --only story
```

Rendered captures, including a close-up of the reimported reach pose, are documented in `tests/README.md`.

## Alternative storyline

The optional **Canyon Challenge** reuses the approved garage PNG and procedural canyon/start-gate backgrounds, but replaces the 3D character with `alternative_driver.png`. The same transparent bust appears in all five steps and the reward. `StoryMode` hides and disables the original `DriverPreview` in this variant and restores it when switching back; the original story, racing-menu model, and seated driver are unchanged. The alternative has independent session completion and offers Canyon Sprint instead of Alpine Ring.

### Alternative portrait source and regeneration

The selected source is the user-supplied `assets/images/Cute_female_racing_driver_full.jpeg` (768×512), SHA-256 `e3a024209004280f6b81003430e3650c7298db46feb7f7052a3f38163c5654dc`. No external license or provenance was supplied; the derived portrait is used at the user's explicit request. The source JPEG is a local regeneration input, not a runtime dependency or a file included in the repository; supply the exact hash-matching file at that path when regenerating. `assets/images/.gdignore` excludes that source folder from Godot import/export; only the derived PNG under `assets/story/` is a runtime resource. The other local JPEG is not used.

The accepted cutout uses rembg 2.0.100's `u2net_human_seg` model because an anime-general pass also retained the nearby race car. The tested ONNX model is 175,997,641 bytes with SHA-256 `01eb6a29a5c4d8edb30b56adad9bb3a2a0535338e480724a213e0acfd2d1c73c`. The preparation script verifies the source hash and every retained segmentation RGB pixel against the decoded, hash-verified source, then trims transparent side margins, crops a 332×400 bust, and fades its final 30 rows behind the dialogue panel. This rejects segmentation produced from the other JPEG even if the correct source file is supplied separately. It does not use the source photo background.

```bash
# Requires rembg with CPU+CLI support and Pillow.
rembg i -m u2net_human_seg \
  assets/images/Cute_female_racing_driver_full.jpeg \
  /tmp/alternative-driver-human.png
python3 tools/prepare_alternative_driver.py \
  --source assets/images/Cute_female_racing_driver_full.jpeg \
  --segmented /tmp/alternative-driver-human.png \
  --output assets/story/alternative_driver.png
```

The accepted runtime PNG is 205,450 bytes with SHA-256 `977796d4a848fb60562d6e10394c1bc8c7636c02f888fa0100aa550648e07854`. Model-version changes can alter segmentation edges, so inspect a fresh cutout and the rendered story captures before accepting a regenerated asset.

Its separate mode-menu button is hidden by default. **Controls → Show alternative storyline** reveals or hides the button and saves the preference as `show_alternative` in the `[story]` section of `user://controls.cfg`. Reset defaults hides it again. The original story remains visible and unchanged.

## Final validation

The alternative-portrait change passed the combined full suite **15/15 groups** and the final original/alternative targeted run **2/2 groups**. All 12 telemetry laps completed in **48.18–61.13 seconds**, with **0 hard-contact frames** and **0 recoveries**; all **24 ramp cases** passed. All 72 flat summaries and 12 lap summaries exactly match the pre-portrait run. The four portrait source-binding unit tests passed, and regeneration reproduced the accepted PNG byte-for-byte while mismatched source/segmentation input was rejected.

All **18 rendered PNG captures** completed with zero failures. The alternative garage, canyon, start gate, and reward were visually inspected with the new bust and no source-photo background or visible lower-edge ghosting. Original-story captures remained pixel-identical; the racing menu was visually unchanged apart from a mouse-hover highlight. A clean minimal-project import confirmed `PORTRAIT_RESOURCE=true` and both source JPEG resources false. The independent reviewer found no runtime blocker; its provenance and reactivation coverage findings were addressed with retained-RGB validation, four unit tests, and an explicit `UPDATE_ALWAYS` restoration assertion. Follow-up review confirmed both findings resolved and reported no remaining blocking issues.
