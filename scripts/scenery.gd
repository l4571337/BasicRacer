class_name ComicScenery
extends Node3D

## Track-aware comic scenery built from curated CC0 GLBs and rounded procedural
## landforms. Props are batched; RaceTrack owns drivable/verge collision.
var track: RaceTrack
var track_type: int = RaceTrack.TrackType.ALPINE
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _library: SceneryAssetLibrary = SceneryAssetLibrary.new()
var _batches: Dictionary = {}


func _ready() -> void:
    _rebuild()


func set_track(new_track: RaceTrack) -> void:
    if track == new_track and get_child_count() > 0:
        if new_track == null or track_type == new_track.track_type:
            return
    track = new_track
    if new_track != null:
        track_type = new_track.track_type
    _rebuild()


func set_track_type(type: int) -> void:
    # Kept for callers of the old API. Main now supplies the actual track so
    # same-biome replacements cannot leave stale scenery behind.
    if track != null and is_instance_valid(track) and track.track_type != type:
        track_type = type
        return
    track_type = type
    _rebuild()


func _rebuild() -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()
    _batches.clear()
    if track == null and track_type != RaceTrack.TrackType.HANDLING:
        return
    if track != null and not is_instance_valid(track):
        track = null
        return
    _rng.seed = 92821 + track_type * 997
    if track_type == RaceTrack.TrackType.HANDLING:
        _build_clouds()
        _flush_batches()
        return
    _build_start_area()
    _build_background()
    _build_midground()
    _build_trackside()
    _build_meadow_patches()
    _build_ground_cover()
    _build_clouds()
    _flush_batches()


func _build_start_area() -> void:
    var progress: float = 0.0
    var center: Vector3 = track.center_at(progress)
    var lateral: Vector3 = track.normal_at(progress)
    var up: Vector3 = track.surface_normal_at(progress)
    var tangent: Vector3 = track.tangent_at(progress)
    var gantry_basis: Basis = Basis(lateral, up, tangent)
    var gantry_scale: Vector3 = Vector3(track.track_width / 12.0 * 1.08, 1.0, 1.0)
    _queue_normalized("start_gantry", Transform3D(gantry_basis.scaled_local(gantry_scale), center + up * 0.06))

    var facing: float = atan2(tangent.x, tangent.z)
    _queue_at("grandstand", 0.012, -1.0, 8.0, Vector3.ONE * 1.35, facing, false)
    _queue_at("event_tent", 0.988, 1.0, 9.0, Vector3.ONE * 1.25, facing + PI, false)
    for side in [-1.0, 1.0]:
        _queue_at("green_flag" if side < 0.0 else "red_flag", 0.008, side, 1.9, Vector3.ONE * 1.45, facing, false)
        _queue_at("signpost", 0.965 if side < 0.0 else 0.035, side, 2.2, Vector3.ONE * 1.35, facing, false)
    for index in range(8):
        var side: float = -1.0 if index % 2 == 0 else 1.0
        _queue_at("traffic_cone", 0.014 + float(index) * 0.003, side, 0.85, Vector3.ONE, 0.0, false)


func _build_background() -> void:
    _build_landforms()
    for index in range(20):
        var progress: float = fposmod(float(index) / 20.0 + _rng.randf_range(-0.010, 0.010), 1.0)
        var side: float = -1.0 if index % 2 == 0 else 1.0
        var key: String
        var scale: float
        var distance: float
        match track_type:
            RaceTrack.TrackType.CANYON:
                key = "dead_tree" if index % 3 == 0 else "short_cactus"
                scale = _rng.randf_range(1.0, 1.8) if key == "dead_tree" else _rng.randf_range(1.2, 2.0)
                distance = _rng.randf_range(45.0, 75.0)
            RaceTrack.TrackType.RALLY:
                key = ["oak", "broad_tree", "group_trees", "oak"][index % 4]
                scale = _rng.randf_range(0.85, 1.30) if key == "group_trees" else _rng.randf_range(1.0, 1.6)
                distance = _rng.randf_range(38.0, 75.0)
            _:
                key = "tall_pine" if index % 2 == 0 else "pine"
                scale = _rng.randf_range(1.0, 1.8)
                distance = _rng.randf_range(45.0, 75.0)
        _queue_at(key, progress, side, distance, Vector3.ONE * scale, _rng.randf_range(0.0, TAU), false)


func _build_landforms() -> void:
    var count: int = 8 if track_type == RaceTrack.TrackType.RALLY else 12
    var landforms: Array[Transform3D] = []
    var snowy_landforms: Array[Transform3D] = []
    for index in range(count):
        var progress: float = fposmod(float(index) / float(count) + _rng.randf_range(-0.015, 0.015), 1.0)
        # The selected layouts run counterclockwise, so +normal is outward.
        # Keep large landforms out of the infield and away from other sections.
        var side: float = 1.0
        var distance: float
        var width: float
        var height: float
        match track_type:
            RaceTrack.TrackType.CANYON:
                distance = _rng.randf_range(80.0, 125.0)
                width = _rng.randf_range(20.0, 38.0)
                height = _rng.randf_range(15.0, 32.0)
            RaceTrack.TrackType.RALLY:
                distance = _rng.randf_range(65.0, 105.0)
                width = _rng.randf_range(25.0, 45.0)
                height = _rng.randf_range(8.0, 16.0)
            _:
                distance = _rng.randf_range(85.0, 130.0)
                width = _rng.randf_range(18.0, 32.0)
                height = _rng.randf_range(18.0, 38.0)
        var depth: float = width * _rng.randf_range(0.75, 1.10)
        var position: Vector3 = track.verge_point(progress, side, distance)
        var info: Dictionary = track.get_track_info(position)
        if float(info["distance"]) < track.track_width * 0.5 + maxf(width, depth) + 4.0:
            continue
        position.y = track.terrain_height_at(position) - height * 0.08
        var basis: Basis = Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled_local(Vector3(width, height, depth))
        var placement: Transform3D = Transform3D(basis, position)
        if track_type == RaceTrack.TrackType.ALPINE and index % 4 == 0:
            snowy_landforms.append(placement)
        else:
            landforms.append(placement)
    _flush_landforms(landforms, false)
    _flush_landforms(snowy_landforms, true)


func _landform_color(height: float, angle: float, snowy: bool) -> Color:
    var base: Color = Color("79b85a")
    var middle: Color = Color("9bcf72")
    var top: Color = Color("c0dc8f")
    if track_type == RaceTrack.TrackType.CANYON:
        base = Color("d99a62")
        middle = Color("e5ae78")
        top = Color("f2c99a")
    elif track_type == RaceTrack.TrackType.RALLY:
        base = Color("5f914f")
        middle = Color("7eae63")
        top = Color("a4c77f")
    var blend: float = clampf(height / 0.78, 0.0, 1.0)
    blend = blend * blend * (3.0 - 2.0 * blend)
    var color: Color = base.lerp(middle, blend).lerp(top, clampf((height - 0.55) / 0.45, 0.0, 0.55))
    if snowy:
        var snow: float = clampf((height - 0.66) / 0.26, 0.0, 1.0)
        snow = snow * snow * (3.0 - 2.0 * snow)
        color = color.lerp(Color("fff4e0"), snow)
    var shade: float = 0.88 + 0.12 * (0.5 + 0.5 * cos(angle - 0.70))
    return Color(color.r * shade, color.g * shade, color.b * shade, color.a)


func _make_landform_mesh(snowy: bool) -> ArrayMesh:
    var radial_segments: int = 16
    var rings: int = 6
    var vertices: PackedVector3Array = PackedVector3Array()
    var colors: PackedColorArray = PackedColorArray()
    var indices: PackedInt32Array = PackedInt32Array()
    for ring in range(rings):
        var height: float = float(ring) / float(rings)
        var radius: float = pow(1.0 - height, 0.72)
        for segment in range(radial_segments):
            var angle: float = float(segment) / float(radial_segments) * TAU
            var irregular: float = 1.0 + 0.07 * sin(angle * 3.0 + float(ring) * 0.8) \
                + 0.04 * cos(angle * 5.0 - float(ring) * 0.4)
            vertices.append(Vector3(cos(angle) * radius * irregular, height, sin(angle) * radius * irregular * 0.82))
            colors.append(_landform_color(height, angle, snowy))
    var top_index: int = vertices.size()
    vertices.append(Vector3(0.0, 1.0, 0.0))
    colors.append(_landform_color(1.0, 0.0, snowy))
    for ring in range(rings - 1):
        for segment in range(radial_segments):
            var next: int = (segment + 1) % radial_segments
            var a: int = ring * radial_segments + segment
            var b: int = ring * radial_segments + next
            var c: int = (ring + 1) * radial_segments + segment
            var d: int = (ring + 1) * radial_segments + next
            indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
    for segment in range(radial_segments):
        var next: int = (segment + 1) % radial_segments
        indices.append_array(PackedInt32Array([(rings - 1) * radial_segments + segment, (rings - 1) * radial_segments + next, top_index]))
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_COLOR] = colors
    arrays[Mesh.ARRAY_INDEX] = indices
    var mesh: ArrayMesh = ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    return mesh


func _flush_landforms(transforms: Array[Transform3D], snowy: bool) -> void:
    if transforms.is_empty():
        return
    var multimesh: MultiMesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = _make_landform_mesh(snowy)
    multimesh.instance_count = transforms.size()
    for index in range(transforms.size()):
        multimesh.set_instance_transform(index, transforms[index])
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = Color.WHITE
    material.vertex_color_use_as_albedo = true
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
    instance.name = "ComicSnowLandforms" if snowy else "ComicLandforms"
    instance.multimesh = multimesh
    instance.material_override = material
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)


func _build_midground() -> void:
    for index in range(54):
        var progress: float = fposmod(float(index) / 54.0 + _rng.randf_range(-0.007, 0.007), 1.0)
        var side: float = -1.0 if index % 2 == 0 else 1.0
        var distance: float = _rng.randf_range(12.0, 28.0)
        var key: String
        var scale: float
        match track_type:
            RaceTrack.TrackType.CANYON:
                key = ["tall_rock", "short_cactus", "dead_tree"][index % 3]
                scale = _rng.randf_range(0.80, 1.40)
            RaceTrack.TrackType.RALLY:
                key = ["oak", "broad_tree", "group_trees"][index % 3]
                scale = _rng.randf_range(0.75, 1.15)
            _:
                key = ["pine", "tall_pine", "broad_tree"][index % 3]
                scale = _rng.randf_range(0.75, 1.25)
        _queue_at(key, progress, side, distance, Vector3.ONE * scale, _rng.randf_range(0.0, TAU), true)


func _build_trackside() -> void:
    for index in range(110):
        var progress: float = fposmod(float(index) / 110.0 + _rng.randf_range(-0.004, 0.004), 1.0)
        var side: float = -1.0 if index % 2 == 0 else 1.0
        var distance: float = _rng.randf_range(4.2, 8.5)
        var key: String
        var scale: float
        match track_type:
            RaceTrack.TrackType.CANYON:
                key = ["short_cactus", "tall_cactus", "flowering_cactus", "dead_tree", "tall_rock"][index % 5]
                scale = _rng.randf_range(0.65, 1.15)
            RaceTrack.TrackType.RALLY:
                key = ["bush", "fallen_log", "stack_logs", "mossy_rock", "oak"][index % 5]
                scale = _rng.randf_range(0.55, 0.95)
            _:
                key = ["pine", "bush", "tall_rock", "tall_pine"][index % 4]
                scale = _rng.randf_range(0.55, 0.95)
        _queue_at(key, progress, side, distance, Vector3.ONE * scale, _rng.randf_range(0.0, TAU), true)


func _build_meadow_patches() -> void:
    for index in range(140):
        var progress: float = _rng.randf_range(0.0, 1.0)
        var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
        var distance: float = _rng.randf_range(5.0, 14.0)
        var key: String
        match track_type:
            RaceTrack.TrackType.CANYON:
                key = ["grass_tuft", "mossy_rock", "short_cactus"][index % 3]
            RaceTrack.TrackType.RALLY:
                key = ["fern", "wildflowers", "bush"][index % 3]
            _:
                key = ["wildflowers", "bush", "fern"][index % 3]
        var scale: float = _rng.randf_range(0.75, 1.50)
        _queue_at(key, progress, side, distance, Vector3.ONE * scale, _rng.randf_range(0.0, TAU), true)


func _build_ground_cover() -> void:
    for index in range(280):
        var progress: float = _rng.randf_range(0.0, 1.0)
        var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
        var distance: float = _rng.randf_range(0.90, 5.0)
        var key: String
        match track_type:
            RaceTrack.TrackType.CANYON:
                key = "mossy_rock" if index % 4 == 0 else "grass_tuft"
            RaceTrack.TrackType.RALLY:
                key = ["fern", "wildflowers", "grass_tuft"][index % 3]
            _:
                key = ["wildflowers", "grass_tuft", "bush"][index % 3]
        var scale: float = _rng.randf_range(1.0, 1.80)
        if key == "bush":
            scale = _rng.randf_range(0.65, 1.10)
        _queue_at(key, progress, side, distance, Vector3.ONE * scale, _rng.randf_range(0.0, TAU), true)


func _build_clouds() -> void:
    for index in range(11):
        var angle: float = _rng.randf_range(0.0, TAU)
        var radius: float = _rng.randf_range(260.0, 460.0)
        var position: Vector3 = Vector3(cos(angle) * radius, _rng.randf_range(62.0, 105.0), sin(angle) * radius)
        var scale: float = _rng.randf_range(1.8, 3.4)
        var basis: Basis = Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled_local(Vector3.ONE * scale)
        # Clouds keep their source transform and sky elevation; do not ground-snap them.
        _queue("cloud", Transform3D(basis, position), true)


func _queue_at(
    key: String,
    progress: float,
    side: float,
    distance: float,
    scale: Vector3,
    yaw: float,
    check_start: bool
) -> void:
    if track == null:
        return
    var position: Vector3 = track.verge_point(progress, side, distance)
    if distance > float(RaceTrack.VERGE_DISTANCES[RaceTrack.VERGE_DISTANCES.size() - 1]):
        position.y = track.terrain_height_at(position)
    var ground_offset: float = 0.03
    if key in ["mountain", "rocky_mountain", "mountain_with_trees", "group_trees"]:
        ground_offset -= 0.18 * maxf(scale.x, scale.z)
    position.y += ground_offset
    if not _prop_allowed(key, progress, position, scale, check_start):
        return
    var basis: Basis = Basis(Vector3.UP, yaw).scaled_local(scale)
    _queue_normalized(key, Transform3D(basis, position))


func _prop_allowed(
    key: String,
    progress: float,
    position: Vector3,
    scale: Vector3,
    check_start: bool
) -> bool:
    var template: Dictionary = _library.get_template(key)
    if template.is_empty():
        return false
    var info: Dictionary = track.get_track_info(position)
    var radius: float = float(template.get("radius", 0.0)) * maxf(scale.x, scale.z)
    # Use the complete transformed footprint: capping this radius allowed large
    # canopies and rocks to overhang the driving/jump corridor.
    var required: float = track.track_width * 0.5 + radius + 0.30
    if float(info["distance"]) < required:
        return false
    if check_start:
        var start_distance: float = _progress_distance(progress, RaceTrack.START_PROGRESS)
        if start_distance < 0.008 or (start_distance < 0.025 and radius > 1.5):
            return false
    for zone in track.get_jump_zones():
        if progress >= float(zone["clearance_start"]) - 0.008 and progress <= float(zone["runout_end"]) + 0.008:
            if float(info["distance"]) < track.track_width * 0.5 + 7.0:
                return false
    return true


func _progress_distance(a: float, b: float) -> float:
    var difference: float = absf(a - b)
    return minf(difference, 1.0 - difference)


func _queue_normalized(key: String, placement: Transform3D) -> void:
    var template: Dictionary = _library.get_template(key)
    if template.is_empty():
        return
    var bounds: AABB = template["bounds"] as AABB
    placement.origin += placement.basis * Vector3(0.0, -bounds.position.y, 0.0)
    _queue(key, placement, true)


func _queue(key: String, placement: Transform3D, include_parts: bool = true) -> void:
    var template: Dictionary = _library.get_template(key)
    if template.is_empty():
        return
    for part in template.get("parts", []):
        var mesh: Mesh = part["mesh"] as Mesh
        var mesh_id: int = mesh.get_instance_id()
        var material: Material = part["material"] as Material
        if key == "cloud":
            var cloud_material: StandardMaterial3D = StandardMaterial3D.new()
            cloud_material.albedo_color = Color("fff8ec")
            cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            cloud_material.cull_mode = BaseMaterial3D.CULL_DISABLED
            material = cloud_material
        if not _batches.has(mesh_id):
            _batches[mesh_id] = {
                "key": key,
                "mesh": mesh,
                "material": material,
                "transforms": [],
            }
        var local: Transform3D = part["transform"] as Transform3D
        _batches[mesh_id]["transforms"].append(placement * local if include_parts else placement)


func _flush_batches() -> void:
    for batch in _batches.values():
        var transforms: Array = batch["transforms"]
        if transforms.is_empty():
            continue
        var multimesh: MultiMesh = MultiMesh.new()
        multimesh.transform_format = MultiMesh.TRANSFORM_3D
        multimesh.mesh = batch["mesh"] as Mesh
        multimesh.instance_count = transforms.size()
        for index in range(transforms.size()):
            multimesh.set_instance_transform(index, transforms[index])
        var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
        instance.name = "ComicAsset_" + str(batch.get("key", "batch"))
        instance.multimesh = multimesh
        instance.material_override = batch["material"] as Material
        instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(instance)
