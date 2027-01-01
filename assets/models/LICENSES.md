# 3D model sources and licenses

Environment GLB provenance and their separate CC0 license are documented in
[`../scenery/LICENSES.md`](../scenery/LICENSES.md). Rounded landforms, terrain,
track meshes, and placement logic are original procedural game code.

## Driver assets

### Active waitress driver — AvatarSample_B Waitress (custom VRoid license)

`driver_female.glb` (seated racing), `driver_female_menu.glb` (static standing
menu), and `driver_female_story.glb` (skinned Story Mode) are the driver variants
offered by the game. All three are adapted from **AvatarSample_B _ウェイトレスVer**,
using the exact reviewed model at:

- Source page: <https://hub.vroid.com/en/characters/3847115971111863931/models/7796218920145204443>
- Character ID: `3847115971111863931`
- Model ID: `7796218920145204443`
- Reviewed version ID: `4255631416650699596`
- Source: user-supplied VRM 0.0, 20,809,556 bytes; not included in this repository
- Source SHA-256: `0feafc37e07d46b4aefdbb48241aa92352d5d36cc5ce8187f97212b0a35b5ad2`
- License: **Other / custom VRoid Hub terms**, not CC0
- Embedded license: <https://hub.vroid.com/license?allowed_to_use_user=everyone&characterization_allowed_user=everyone&corporate_commercial_use=allow&credit=unnecessary&modification=allow&personal_commercial_use=profit&redistribution=allow&sexual_expression=allow&version=1&violent_expression=allow>

The official permissions allow other-user and avatar use, violent/sexual
expression, corporate and personal commercial use, redistribution, and
modification; credit is unnecessary. Basic Racer intentionally follows a stricter
non-explicit content rule and does not sexualize the character. The adaptation is
not relicensed as CC0. The original Japanese terms, an English summary, embedded
metadata, and modification record are preserved in
[`LICENSE-Waitress-VRoid.txt`](LICENSE-Waitress-VRoid.txt).

The source VRM remains unmodified. The adapted GLB records the exact source page,
model/version IDs, source hash, and custom license URL in its root metadata.
`tools/waitress_source.py` requires this exact user-supplied input and performs no
download; another AvatarSample file is not accepted as a substitute.

### Dedicated standing menu variant

`driver_female_menu.glb` is a separate static export used only by the live start-
menu preview; the seated racing asset is not reused or reshaped for the menu. It
preserves the approved relaxed standing pose, fitted outfit, face, hair, UVs, and
full-resolution PBR/normal textures. Body/outfit subdivision level 2 is the only
supported builder setting. The export has no skins or animations and contains
205,219 triangles, 17 material primitives, and 18 embedded images.

The menu import uses uncompressed embedded textures
(`gltf/embedded_image_handling=3`) and disables generated LODs so the detail is
not reduced. Its source, custom-license terms, and metadata are identical to the
seated waitress variant. Validate both the scene-aware menu export and the pinned
seated asset with:

```bash
python3 tools/validate_waitress_menu.py --model assets/models/driver_female_menu.glb
```

### Story garage variant

`driver_female_story.glb` is a separate skinned export from the same approved
`_rigged.blend`; it is not a bake or replacement of the static menu asset. It
preserves the standing default pose, 205,219 triangles, 17 material primitives,
and 18 embedded images. Its single `Invitation_Idle` clip is exactly 6 seconds at
24 fps with 333 bone TRS channels, subtle spine/head movement, and a measured
0.205 m right-hand reach toward the invitation. The wrist follows the forearm
without an additional animated twist.

Body subdivision produces as many as seven joint influences on some vertices.
The story export preserves all of them as `JOINTS_0/1` and `WEIGHTS_0/1` rather
than truncating to four; Godot imports Body with 8-weight skinning, while Face
and Hair retain their original four or fewer influences. Weight sums and joint
indices, raw default poses, constant unused-bone tracks, quaternion continuity,
and loop-boundary velocity are checked by `tools/build_story_waitress.py`.

The source, custom-license terms, and metadata are identical to the other
waitress variants. The static-menu validator intentionally rejects skins and
animations and does not apply to this asset. Validate the installed story import,
animation, and posed camera envelope with:

```bash
python3 tests/run_driving_tests.py --only story
```

### Legacy male asset — HairSample_Male (CC0; not offered)

`driver_male.glb` remains adapted from **HairSample_Male**. It is retained only
for provenance and is not instantiated or selectable as a driver in the current
game:

- Source: `vroid/beta/HairSample_Male.vrm` at <https://github.com/madjin/vrm-samples>
- Pinned source commit: `e16eb187100149a315ad92c3c9968f1d5baa6c7d`
- License: **CC0 1.0 Universal** — <https://creativecommons.org/publicdomain/zero/1.0/>
- VRoid sample-license FAQ:
  <https://vroid.pixiv.help/hc/en-us/articles/4402614652569-Do-VRoid-Studio-s-sample-models-come-with-conditions-of-use->

The source contains `"licenseName": "CC0"`, which permits modification and
redistribution. Attribution is not required but is retained for provenance.

### Changes made for Basic Racer

- Retained the detailed sculpted anime faces, eyes, hair, hands, and body topology.
- For the waitress, preserved the dark-purple hair, gold irises, face, clips/star
  accessories, and body proportions without recoloring her source textures.
- For the male, retained the established navy hair and red racing-suit palette.
- Removed the reference outfits and created fitted, non-explicit racing garments,
  gloves, shoes, seams, cuffs, and seated finger/leg poses. The waitress has full
  racing sleeves and the established blue/gold palette.
- Applied the poses, joined the static game meshes, optimized large texture maps,
  and embedded every required texture in each GLB.
- Added the separate subdivision-level-2 standing menu export while preserving
  the accepted seated racing mesh and the menu's full-resolution textures.
- Added a separate rigged Story Mode export with a six-second invitation loop,
  preserving the approved static menu and seated assets byte-for-byte.
- Added game metadata identifying each character as an adult (`adult_age = 21`).

| Driver variant | Triangles | Material primitives | Embedded images |
| --- | ---: | ---: | ---: |
| Female waitress, seated racing | 76,963 | 21 | 14 |
| Female waitress, standing menu | 205,219 | 17 | 18 |
| Female waitress, Story Mode | 205,219 | 17 | 18 |
| Male HairSample, legacy unused | 68,784 | 17 | 11 |

No variant requires external texture files. The seated driver, legacy assets, and
cars use **Embed as Basis Universal** so reimporting does not extract loose PNGs.
The detail-critical standing menu and Story Mode variants instead use
uncompressed embedding (mode 3) with LOD generation disabled.

### Verification hashes

```text
0feafc37e07d46b4aefdbb48241aa92352d5d36cc5ce8187f97212b0a35b5ad2  AvatarSample_B_Waitress.vrm
7aeca142dabbc26ba0f5b9c998c8f3cb6df341287d67788427ac837223785a3f  HairSample_Male.vrm
ce9efdff870f3e8d4d1a21f7d8221f534c5df6e1dc13c6c178c88eb62a8c243c  driver_female.glb
948599fa403fac633267b1b5fbe3c55632c3412bcaf03bf6c3e6cd8052723937  driver_female_menu.glb
d93f632b2f3ca3ff51f0340e5dc7e55ffbaf89aa8431135cc51d6d395a2bfba5  driver_female_story.glb
fe1009d932c9580ae9b613961c3e47b5da964e326f9b2dfd3a6d6ff19fe792c3  driver_male.glb
```

Validate the current assets with their explicit profiles:

```bash
python3 tools/validate_driver_glb.py --directory assets/models --female-profile waitress
```

The validator's default female profile remains the legacy CC0 HairSample build;
do not use that default for the current waitress asset. See the README for the
separate male/female rebuild commands and `tools/build_detailed_driver.py` for the
modeling operations. Exported GLB hashes can vary between Blender versions, so the
validator checks structure, counts, embedded dependencies, and exact source
metadata rather than requiring byte-identical exports.

## Legacy formula race car

`race_car.glb` is an original procedural Blender model generated by
`tools/create_models.py`. It has no external texture or model dependencies. It is
retained as a legacy fallback, not as a selectable menu car.

## Kayque rally cars

The four selectable cars in `cars/` are unmodified GLB copies from **Kayque
Rotondo's Rally Cars Low Poly 3D Models**:

- Source: <https://github.com/kayquer/rally-cars-low-poly-3d-models>
- Pack: <https://kkyqr.itch.io/rally-cars-low-poly-3d-models>
- Pinned source commit: `8cfbbb49c0f230852fe197ba0ae6ce880e5bd277`
- License: **CC0 1.0 Universal**; the complete license is included as
  `cars/LICENSE-Kayque-CC0.txt` and at
  <https://creativecommons.org/publicdomain/zero/1.0/>

| Game file | Source model | Instanced triangles |
| --- | --- | ---: |
| `car_pitanga.glb` | `rally_hatchback_pitanga.glb` | 3,754 |
| `car_facho.glb` | `rally_coupe_facho.glb` | 3,858 |
| `car_serrano.glb` | `rally_sedan_serrano.glb` | 4,192 |
| `car_baixio.glb` | `rally_hatchback_baixio.glb` | 4,152 |

Triangle totals count node instances, including the four wheels that share two
mesh definitions. Every source image and buffer is embedded. The Godot import
settings also use **Embed as Basis Universal**
(`gltf/embedded_image_handling=2`), so reimporting does not extract loose PNG
dependencies.

### Changes made for Basic Racer

- Rotate the source front axis from +Z to the game's -Z forward direction.
- Wrap the four source wheel meshes in unsprung steering pivots and separate
  spin nodes, preserving their original geometry, textures, positions, and radii.
- Hide the baked blob-shadow mesh and use the game's real lighting/shadows.
- Duplicate materials per car instance for toon shading and slightly clearer
  dark glass (alpha 0.42) so the waitress remains visible.
- Add data-driven handling presets in `scripts/car_catalog.gd`. Source spec
  sheets supply reference mass and the applied wheelbase, track width, center of
  gravity, and wheel radius; acceleration, top speed, tire grip, steering, and
  suspension are arcade-tuned to each power-to-weight character.
- Fit the detailed adult waitress inside each cabin; she remains the fixed driver
  independently of the car choice, with no avatar-selection option.

### Verification hashes

```text
55036e05b9ce7236f3eeecd25d874ba217fdb4f5db640ca115310a7872e446c9  car_pitanga.glb
526bae12a3177c869b03b7ac224df1182845e07b7bfe443ebec499cda6fe6c1c  car_facho.glb
348a6d039b75635022bd05d712d89ebe92f79700ac587c0e0e9bc52fb250973b  car_serrano.glb
112daf67eed37be466e7dc050726324af33b6fb7f8c578ce19cf75dba770b97b  car_baixio.glb
```
