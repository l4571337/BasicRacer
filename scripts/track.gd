class_name RaceTrack
extends Node3D

enum TrackType { ALPINE, CANYON, RALLY, HANDLING }

# TRACK_COUNT remains the number of timed lap tracks used by records and tests.
# The handling arena is a fourth menu choice but deliberately has no lap table.
const TRACK_COUNT: int = 3
const MENU_TRACK_COUNT: int = 4
const SEGMENTS: int = 512
const START_PROGRESS: float = 0.025
const GROUND_Y: float = -1.0
const JUMP_COLLISION_HEIGHT: float = 5.0
const JUMP_RUNOUT_LENGTH: float = 45.0
const VERGE_DISTANCES = [-0.20, 0.65, 2.40, 3.60, 4.50]
const TERRAIN_SAMPLES: int = 128
const TERRAIN_GRID_STEP: float = 3.0
const TERRAIN_MARGIN: float = 120.0
const TERRAIN_BASE_Y: float = -0.75
const TERRAIN_BLEND_START: float = 2.50
const TERRAIN_BLEND_END: float = 4.50
const TERRAIN_MAX_BANK_RUN: float = 3.50
const TERRAIN_MIN_BANK_RUN: float = 0.90
const TERRAIN_NEAR_OFFSET: float = 0.75
const TERRAIN_FAR_OFFSET: float = 0.18
const VERGE_OUTER_DROP: float = 0.10
const TERRAIN_WEIGHT_BANDWIDTH: float = 12.0
const TERRAIN_BANK_TANGENT: float = 1.73205080757 # tan(60 degrees)
const ALPINE_BANK_TANGENT: float = 2.14450692051 # tan(65 degrees)
const RALLY_JUMP_DEFINITIONS = [
    {"start": 0.310, "length": 7.0, "height": 1.20},
    {"start": 0.499, "length": 7.0, "height": 1.20},
]

# Periodic polar layouts selected after sampling length, curvature, clearance,
# and elevation continuity. Phase places the start on a calm straight; rotation
# gives each biome a distinct orientation without changing its curvature.
const ALPINE_LAYOUT: Dictionary = {
    "radius": 170.0, "z_scale": 0.78,
    "a2": 16.11552993712388, "a3": 34.50754532373969, "a4": -18.493631568932628,
    "p2": 2.819596607253654, "p3": 5.975637369806995, "p4": 5.660479200608665,
    "phase": 0.72265625, "rotation": 0.15,
    "base_y": 4.0, "h1": 0.0, "h2": 12.0, "h3": 6.0, "h5": 2.0, "h9": 0.0,
}
const CANYON_LAYOUT: Dictionary = {
    "radius": 180.0, "z_scale": 0.74,
    "a2": 18.69182824946452, "a3": 33.091327410990914, "a4": 19.989333006301187,
    "p2": 3.264683107595064, "p3": 3.5582651109093333, "p4": 3.464918956609393,
    "phase": 0.19140625, "rotation": -0.55,
    "base_y": 5.0, "h1": 18.0, "h2": 0.0, "h3": 7.0, "h5": 3.0, "h9": 0.0,
}
const RALLY_LAYOUT: Dictionary = {
    "radius": 165.0, "z_scale": 0.78,
    "a2": 10.371002164072657, "a3": 27.90784762084423, "a4": -17.801375131944518,
    "p2": 4.078634529023443, "p3": 0.05368979979582633, "p4": 0.44362089789561177,
    "phase": 0.671875, "rotation": 0.85,
    "base_y": 2.0, "h1": 0.0, "h2": 6.0, "h3": 0.0, "h5": 3.0, "h9": 1.2,
}

var track_type: int = TrackType.ALPINE
var track_width: float = 11.0
var loose_surface: bool = false
var _centers: PackedVector3Array = PackedVector3Array()
var _terrain_centers: PackedVector3Array = PackedVector3Array()
var _terrain_normals: PackedVector3Array = PackedVector3Array()
var _terrain_flat_sources: PackedVector2Array = PackedVector2Array()
var _terrain_flat_segments: PackedVector2Array = PackedVector2Array()
var _terrain_segment_lengths: PackedFloat32Array = PackedFloat32Array()
var _terrain_crests_left: PackedFloat32Array = PackedFloat32Array()
var _terrain_crests_right: PackedFloat32Array = PackedFloat32Array()
var _last_terrain_distance: float = INF
var _last_terrain_crest: float = 0.0
var _cached_length: float = -1.0
var _jump_zones: Array[Dictionary] = []


static func get_track_name(type: int) -> String:
    match type:
        TrackType.CANYON:
            return "Canyon Sprint"
        TrackType.RALLY:
            return "Rally Valley"
        TrackType.HANDLING:
            return "Handling Lab"
        _:
            return "Alpine Ring"


static func get_track_description(type: int) -> String:
    match type:
        TrackType.CANYON:
            return "Race - desert elevation"
        TrackType.RALLY:
            return "Offroad - dirt and jumps"
        TrackType.HANDLING:
            return "Free roam - five handling surfaces"
        _:
            return "Race - alpine elevation"


static func is_offroad(type: int) -> bool:
    return type == TrackType.RALLY


func is_handling_lab() -> bool:
    return track_type == TrackType.HANDLING


# Surface data is shared by the race tracks and the open handling arena. The
# defaults preserve the original road/loose/offroad behavior exactly.
func get_surface_info(world_position: Vector3) -> Dictionary:
    var info: Dictionary = get_track_info(world_position)
    var on_track: bool = float(info.distance) <= track_width * 0.5
    var kind: String = "offroad"
    var label: String = "Offroad"
    if on_track:
        if loose_surface:
            kind = "dirt"
            label = "Dirt"
        else:
            kind = "asphalt"
            label = "Asphalt"
    return {
        "kind": kind,
        "label": label,
        "on_track": on_track,
        "grip_scale": 1.0,
        "additional_drag": 0.0,
        "traction_scale": 1.0,
        "speed_scale": 1.0,
    }


func _ready() -> void:
    _configure_surface()
    _build_center_points()
    _configure_jumps()
    _build_track_meshes()
    _build_natural_containment()
    _build_jumps()


func center_at(progress: float) -> Vector3:
    var layout: Dictionary = ALPINE_LAYOUT
    match track_type:
        TrackType.CANYON:
            layout = CANYON_LAYOUT
        TrackType.RALLY:
            layout = RALLY_LAYOUT
    var angle: float = (progress + float(layout["phase"])) * TAU
    var radius: float = float(layout["radius"]) \
        + float(layout["a2"]) * cos(2.0 * angle + float(layout["p2"])) \
        + float(layout["a3"]) * sin(3.0 * angle + float(layout["p3"])) \
        + float(layout["a4"]) * cos(4.0 * angle + float(layout["p4"]))
    var planar: Vector2 = Vector2(
        radius * cos(angle),
        radius * float(layout["z_scale"]) * sin(angle)
    ).rotated(float(layout["rotation"]))
    var height: float = float(layout["base_y"]) \
        + float(layout["h1"]) * (1.0 - cos(angle)) \
        + float(layout["h2"]) * (1.0 - cos(2.0 * angle)) \
        + float(layout["h3"]) * (1.0 - cos(3.0 * angle)) \
        + float(layout["h5"]) * (1.0 - cos(5.0 * angle)) \
        + float(layout["h9"]) * (1.0 - cos(9.0 * angle))
    return Vector3(planar.x, height, planar.y)


func tangent_at(progress: float) -> Vector3:
    var epsilon: float = 0.0005
    return (center_at(progress + epsilon) - center_at(progress - epsilon)).normalized()


func normal_at(progress: float) -> Vector3:
    var tangent: Vector3 = tangent_at(progress)
    var flat_tangent: Vector3 = Vector3(tangent.x, 0.0, tangent.z).normalized()
    return Vector3(flat_tangent.z, 0.0, -flat_tangent.x).normalized()


func surface_normal_at(progress: float) -> Vector3:
    return tangent_at(progress).cross(normal_at(progress)).normalized()


func get_start_transform() -> Transform3D:
    return get_transform_at(START_PROGRESS)


func get_transform_at(progress: float) -> Transform3D:
    var tangent: Vector3 = tangent_at(progress)
    var surface_normal: Vector3 = surface_normal_at(progress)
    var backward: Vector3 = -tangent
    var right: Vector3 = surface_normal.cross(backward).normalized()
    var up: Vector3 = backward.cross(right).normalized()
    var basis: Basis = Basis(right, up, backward)
    var start_position: Vector3 = center_at(progress) + surface_normal * 0.08
    return Transform3D(basis, start_position)


func get_track_info(world_position: Vector3) -> Dictionary:
    if _centers.is_empty():
        _build_center_points()

    var point: Vector3 = Vector3(world_position.x, 0.0, world_position.z)
    var best_distance: float = INF
    var best_progress: float = 0.0
    var best_center: Vector3 = Vector3.ZERO

    for i in range(SEGMENTS):
        var a: Vector3 = _centers[i]
        var b: Vector3 = _centers[(i + 1) % SEGMENTS]
        var a_flat: Vector3 = Vector3(a.x, 0.0, a.z)
        var b_flat: Vector3 = Vector3(b.x, 0.0, b.z)
        var segment: Vector3 = b_flat - a_flat
        var length_squared: float = segment.length_squared()
        if length_squared < 0.000001:
            continue
        var projection: float = clampf((point - a_flat).dot(segment) / length_squared, 0.0, 1.0)
        var closest_flat: Vector3 = a_flat + segment * projection
        var distance_squared: float = point.distance_squared_to(closest_flat)

        if distance_squared < best_distance:
            best_distance = distance_squared
            best_progress = (float(i) + projection) / float(SEGMENTS)
            best_center = a.lerp(b, projection)

    return {
        "progress": best_progress,
        "distance": sqrt(best_distance),
        "center": best_center,
        "normal": surface_normal_at(best_progress),
        "tangent": tangent_at(best_progress),
    }


func is_on_track(world_position: Vector3) -> bool:
    return float(get_track_info(world_position).distance) <= track_width * 0.5


func get_length() -> float:
    if _centers.is_empty():
        _build_center_points()
    if _cached_length >= 0.0:
        return _cached_length
    _cached_length = 0.0
    for i in range(SEGMENTS):
        _cached_length += _centers[i].distance_to(_centers[(i + 1) % SEGMENTS])
    return _cached_length


func _configure_surface() -> void:
    match track_type:
        TrackType.CANYON:
            track_width = 10.0
            loose_surface = false
        TrackType.RALLY:
            track_width = 14.0
            loose_surface = true
        _:
            track_width = 11.0
            loose_surface = false


func _configure_jumps() -> void:
    _jump_zones.clear()
    if track_type != TrackType.RALLY:
        return
    var track_length: float = get_length()
    for definition in RALLY_JUMP_DEFINITIONS:
        var start: float = float(definition["start"])
        var ramp_length: float = float(definition["length"])
        var lip: float = start + ramp_length / track_length
        _jump_zones.append({
            "start": start,
            "lip": lip,
            "length": ramp_length,
            "height": float(definition["height"]),
            "width": track_width * 0.86,
            "clearance_start": maxf(0.0, start - 5.0 / track_length),
            "runout_end": lip + JUMP_RUNOUT_LENGTH / track_length,
        })


func get_jump_zones() -> Array[Dictionary]:
    return _jump_zones.duplicate(true)


func _build_jumps() -> void:
    if _jump_zones.is_empty():
        return
    var top_material: StandardMaterial3D = _make_material(Color("a77b50"), 0.96)
    var side_material: StandardMaterial3D = _make_material(Color("4c382b"), 0.98)
    var lip_material: StandardMaterial3D = _make_material(Color("f2c14e"), 0.86)
    var stripe_material: StandardMaterial3D = _make_material(Color("d8c49a"), 0.90)
    for zone in _jump_zones:
        _build_jump(zone, top_material, side_material, lip_material, stripe_material)


func _build_jump(
    zone: Dictionary,
    top_material: Material,
    side_material: Material,
    lip_material: Material,
    stripe_material: Material
) -> void:
    var steps: int = 10
    var start: float = float(zone["start"])
    var lip: float = float(zone["lip"])
    var ramp_length: float = float(zone["length"])
    var height: float = float(zone["height"])
    var width: float = float(zone["width"])
    var vertices: PackedVector3Array = PackedVector3Array()
    var normals: PackedVector3Array = PackedVector3Array()
    var indices: PackedInt32Array = PackedInt32Array()
    var top_indices: PackedInt32Array = PackedInt32Array()
    var side_indices: PackedInt32Array = PackedInt32Array()

    for step in range(steps + 1):
        var fraction: float = float(step) / float(steps)
        var progress: float = lerpf(start, lip, fraction)
        var surface_normal: Vector3 = surface_normal_at(progress)
        var center: Vector3 = center_at(progress) + surface_normal * 0.035
        var lateral: Vector3 = normal_at(progress)
        var bottom_left: Vector3 = center - lateral * width * 0.5
        var bottom_right: Vector3 = center + lateral * width * 0.5
        var top_offset: Vector3 = surface_normal * height * fraction
        vertices.append(bottom_left)
        vertices.append(bottom_right)
        vertices.append(bottom_left + top_offset)
        vertices.append(bottom_right + top_offset)
        var ramp_normal: Vector3 = (surface_normal - tangent_at(progress) * height / ramp_length).normalized()
        for side in range(4):
            normals.append(ramp_normal)

    for step in range(steps):
        var current: int = step * 4
        var next: int = (step + 1) * 4
        var top_faces: PackedInt32Array = PackedInt32Array([
            current + 2, next + 2, current + 3,
            current + 3, next + 2, next + 3,
        ])
        var side_faces: PackedInt32Array = PackedInt32Array([
            current, current + 1, next,
            current + 1, next + 1, next,
            current, next, current + 2,
            current + 2, next, next + 2,
            current + 1, current + 3, next + 1,
            current + 3, next + 3, next + 1,
        ])
        top_indices.append_array(top_faces)
        side_indices.append_array(side_faces)
        indices.append_array(top_faces)
        indices.append_array(side_faces)
    var last: int = steps * 4
    var lip_faces: PackedInt32Array = PackedInt32Array([
        last, last + 2, last + 1,
        last + 1, last + 2, last + 3,
    ])
    side_indices.append_array(lip_faces)
    indices.append_array(lip_faces)

    var suffix: String = str(int(start * 1000.0))
    _add_mesh(vertices, normals, top_indices, top_material, "RallyJumpTop_" + suffix)
    _add_mesh(vertices, normals, side_indices, side_material, "RallyJumpSides_" + suffix)
    _add_collision(vertices, indices, "RallyJumpCollision_" + suffix)

    var lip_transform: Transform3D = get_transform_at(lip)
    var lip_position: Vector3 = center_at(lip) + surface_normal_at(lip) * (height + 0.075)
    _add_jump_stripe(
        "RallyJumpLip_" + suffix, Vector3(width, 0.10, 0.42),
        lip_transform.basis, lip_position, lip_material
    )
    for fraction in [0.33, 0.66]:
        var progress: float = lerpf(start, lip, fraction)
        var surface_normal: Vector3 = surface_normal_at(progress)
        var tangent: Vector3 = tangent_at(progress)
        var ramp_normal: Vector3 = (surface_normal - tangent * height / ramp_length).normalized()
        var ramp_forward: Vector3 = (tangent - ramp_normal * tangent.dot(ramp_normal)).normalized()
        var backward: Vector3 = -ramp_forward
        var right: Vector3 = ramp_normal.cross(backward).normalized()
        var up: Vector3 = backward.cross(right).normalized()
        var stripe_position: Vector3 = center_at(progress) + surface_normal * (height * fraction + 0.045)
        _add_jump_stripe(
            "RallyJumpStripe_" + suffix + "_" + str(fraction), Vector3(width * 0.92, 0.035, 0.30),
            Basis(right, up, backward), stripe_position, stripe_material
        )


func _add_jump_stripe(
    stripe_name: String,
    size: Vector3,
    stripe_basis: Basis,
    stripe_position: Vector3,
    material: Material
) -> void:
    var stripe: MeshInstance3D = MeshInstance3D.new()
    stripe.name = stripe_name
    var box: BoxMesh = BoxMesh.new()
    box.size = size
    stripe.mesh = box
    stripe.material_override = material
    stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    stripe.transform = Transform3D(stripe_basis, stripe_position)
    add_child(stripe)


func _build_center_points() -> void:
    _centers.clear()
    _cached_length = -1.0
    for i in range(SEGMENTS):
        _centers.append(center_at(float(i) / float(SEGMENTS)))


func _build_track_meshes() -> void:
    var road_color: Color = Color("30343b")
    var line_color: Color = Color("f4f4f4")
    match track_type:
        TrackType.CANYON:
            road_color = Color("4a3b45")
            line_color = Color("ffe0a3")
        TrackType.RALLY:
            road_color = Color("79563a")
            line_color = Color("d8c49a")

    var road_material: StandardMaterial3D = _make_material(road_color, 0.98)
    _add_ring(0.0, track_width, 0.02, road_material, true)

    var line_material: StandardMaterial3D = _make_material(line_color, 0.9)
    _add_ring(-track_width * 0.5 + 0.3, 0.22, 0.04, line_material)
    _add_ring(track_width * 0.5 - 0.3, 0.22, 0.04, line_material)
    _build_start_line(line_color)


func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
    material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    return material


func _add_ring(offset: float, width: float, height: float, material: Material, solid: bool = false) -> void:
    var vertices: PackedVector3Array = PackedVector3Array()
    var normals: PackedVector3Array = PackedVector3Array()
    var indices: PackedInt32Array = PackedInt32Array()

    for i in range(SEGMENTS + 1):
        var progress: float = float(i) / float(SEGMENTS)
        var lateral: Vector3 = normal_at(progress)
        var surface_normal: Vector3 = surface_normal_at(progress)
        var center: Vector3 = center_at(progress) + lateral * offset
        var left: Vector3 = center - lateral * width * 0.5 + surface_normal * height
        var right: Vector3 = center + lateral * width * 0.5 + surface_normal * height
        vertices.append(left)
        vertices.append(right)
        normals.append(surface_normal)
        normals.append(surface_normal)

    for i in range(SEGMENTS):
        var a: int = i * 2
        var b: int = a + 1
        var c: int = a + 2
        var d: int = a + 3
        indices.append(a)
        indices.append(c)
        indices.append(b)
        indices.append(b)
        indices.append(c)
        indices.append(d)

    _add_mesh(vertices, normals, indices, material, "TrackSurface")
    if solid:
        _add_collision(vertices, indices, "RoadCollision")


func natural_height_at(progress: float, side: float = 0.0) -> float:
    var wave: float = 0.5 + 0.5 * sin(progress * TAU * 3.0 + float(track_type) * 1.7 + side * 0.85)
    var variation: float = 0.95 + 0.05 * sin(progress * TAU * 9.0 + side * 1.9)
    var height: float = (2.0 + wave * 0.35) * variation
    match track_type:
        TrackType.CANYON:
            height = (2.4 + wave * 0.45) * variation
        TrackType.RALLY:
            height = (1.8 + wave * 0.30) * variation
    # Raise the natural bank through the complete jump envelope. The short
    # fades keep the mesh continuous while preserving full height at the lip.
    var track_length: float = maxf(get_length(), 1.0)
    var fade: float = 3.0 / track_length
    for zone in _jump_zones:
        var start: float = float(zone["clearance_start"])
        var end: float = float(zone["runout_end"])
        if progress >= start and progress <= end:
            var blend: float = clampf(minf((progress - start) / fade, (end - progress) / fade), 0.0, 1.0)
            height = maxf(height, lerpf(height, JUMP_COLLISION_HEIGHT, blend))
    return height


func _smooth01(value: float) -> float:
    var fraction: float = clampf(value, 0.0, 1.0)
    return fraction * fraction * (3.0 - 2.0 * fraction)


func _terrain_relief(world_position: Vector3, distance: float) -> float:
    var fade: float = _smooth01((distance - 10.0) / 35.0)
    var outer_fade: float = _smooth01((105.0 - distance) / 35.0)
    var amplitude: float = 7.0
    match track_type:
        TrackType.CANYON:
            amplitude = 4.5
        TrackType.RALLY:
            amplitude = 5.0
    var broad: float = sin(world_position.x * 0.025 + sin(world_position.z * 0.017) * 1.4) \
        * cos(world_position.z * 0.021 - world_position.x * 0.011)
    var detail: float = sin(world_position.x * 0.061 + world_position.z * 0.037) \
        * cos(world_position.z * 0.053 - world_position.x * 0.029)
    # Positive relief cannot create clamped troughs or z-fight the ground plane.
    return (amplitude * (0.5 + 0.5 * broad) + 0.65 * (0.5 + 0.5 * detail)) * fade * outer_fade


func get_bank_tangent() -> float:
    return ALPINE_BANK_TANGENT if track_type == TrackType.ALPINE else TERRAIN_BANK_TANGENT


func _visual_base_height(center_y: float, crest: float, distance: float, below_road: bool) -> float:
    if distance < 0.0:
        return center_y - 0.35 if below_road else center_y + 0.02
    if distance <= 0.65:
        return center_y + lerpf(0.02, 0.10, _smooth01(distance / 0.65))
    var bank_run: float = minf(TERRAIN_MAX_BANK_RUN, maxf(TERRAIN_MIN_BANK_RUN, 1.5 * maxf(crest - 0.10, 0.0) / get_bank_tangent()))
    var bank_end: float = 0.65 + bank_run
    if distance <= bank_end:
        var bank: float = _smooth01((distance - 0.65) / bank_run)
        return center_y + lerpf(0.10, crest, bank)
    var falloff: float = 32.0 + maxf(center_y - GROUND_Y, 0.0) * 0.85
    var fraction: float = (distance - bank_end) / falloff
    return lerpf(center_y + crest, TERRAIN_BASE_Y, _smooth01(fraction))


# Return a point on the short, unfolded natural verge. Its outer rings blend
# into the same continuous height function used by the broad landscape.
func verge_point(progress: float, side: float, distance: float) -> Vector3:
    var center: Vector3 = center_at(progress)
    var point: Vector3 = center + normal_at(progress) * side * (track_width * 0.5 + distance)
    var crest: float = natural_height_at(progress, side)
    point.y = _visual_base_height(center.y, crest, distance, false) + _terrain_relief(point, distance)
    if distance > TERRAIN_BLEND_START:
        var blend: float = _smooth01((distance - TERRAIN_BLEND_START) / (TERRAIN_BLEND_END - TERRAIN_BLEND_START))
        var continuous: float = _continuous_terrain_height(point) - VERGE_OUTER_DROP
        point.y = lerpf(point.y, continuous, blend)
    return point


func _ensure_terrain_centers() -> void:
    if not _terrain_centers.is_empty():
        return
    for index in range(TERRAIN_SAMPLES):
        var next: int = (index + 1) % TERRAIN_SAMPLES
        var progress: float = float(index) / float(TERRAIN_SAMPLES)
        var next_progress: float = float(next) / float(TERRAIN_SAMPLES)
        var center: Vector3 = center_at(progress)
        var next_center: Vector3 = center_at(next_progress)
        var source: Vector2 = Vector2(center.x, center.z)
        var segment: Vector2 = Vector2(next_center.x - center.x, next_center.z - center.z)
        _terrain_centers.append(center)
        _terrain_normals.append(normal_at(progress))
        _terrain_flat_sources.append(source)
        _terrain_flat_segments.append(segment)
        _terrain_segment_lengths.append(segment.length_squared())
        _terrain_crests_left.append(natural_height_at(progress, -1.0))
        _terrain_crests_right.append(natural_height_at(progress, 1.0))


# Find the nearest projection first, then blend only candidates inside a compact
# bandwidth. Candidates enter/leave with zero weight, so medial-axis crossings
# do not pop. Full profile evaluation is skipped for all distant segments.
func _continuous_terrain_height(world_position: Vector3) -> float:
    _ensure_terrain_centers()
    var point: Vector2 = Vector2(world_position.x, world_position.z)
    var nearest_squared: float = INF
    for index in range(TERRAIN_SAMPLES):
        var source: Vector2 = _terrain_flat_sources[index]
        var segment: Vector2 = _terrain_flat_segments[index]
        var length_squared: float = _terrain_segment_lengths[index]
        if length_squared < 0.000001:
            continue
        var projection: float = clampf((point - source).dot(segment) / length_squared, 0.0, 1.0)
        var closest: Vector2 = source + segment * projection
        nearest_squared = minf(nearest_squared, point.distance_squared_to(closest))
    var nearest_distance: float = sqrt(nearest_squared)
    var bandwidth: float = TERRAIN_WEIGHT_BANDWIDTH
    var candidate_limit: float = nearest_squared + 2.0 * nearest_distance * bandwidth + bandwidth * bandwidth
    var weight_sum: float = 0.0
    var height_sum: float = 0.0
    var distance_sum: float = 0.0
    var crest_sum: float = 0.0
    for index in range(TERRAIN_SAMPLES):
        var source: Vector2 = _terrain_flat_sources[index]
        var segment: Vector2 = _terrain_flat_segments[index]
        var length_squared: float = _terrain_segment_lengths[index]
        if length_squared < 0.000001:
            continue
        var projection: float = clampf((point - source).dot(segment) / length_squared, 0.0, 1.0)
        var closest: Vector2 = source + segment * projection
        var distance_squared: float = point.distance_squared_to(closest)
        if distance_squared > candidate_limit:
            continue
        var delta: float = sqrt(distance_squared) - nearest_distance
        var weight: float = maxf(0.0, 1.0 - delta / bandwidth)
        weight *= weight
        if weight <= 0.0:
            continue
        var next: int = (index + 1) % TERRAIN_SAMPLES
        var center: Vector3 = _terrain_centers[index].lerp(_terrain_centers[next], projection)
        var lateral: Vector3 = _terrain_normals[index].lerp(_terrain_normals[next], projection).normalized()
        var side: float = 1.0 if (world_position - center).dot(lateral) >= 0.0 else -1.0
        var crest: float
        if side > 0.0:
            crest = lerpf(_terrain_crests_right[index], _terrain_crests_right[next], projection)
        else:
            crest = lerpf(_terrain_crests_left[index], _terrain_crests_left[next], projection)
        var edge_distance: float = sqrt(distance_squared) - track_width * 0.5
        var base_height: float = _visual_base_height(center.y, crest, edge_distance, true)
        weight_sum += weight
        height_sum += base_height * weight
        distance_sum += edge_distance * weight
        crest_sum += crest * weight
    _last_terrain_distance = nearest_distance - track_width * 0.5
    if weight_sum <= 0.0:
        _last_terrain_crest = 0.0
        return TERRAIN_BASE_Y
    var blended_distance: float = distance_sum / weight_sum
    _last_terrain_crest = crest_sum / weight_sum
    return height_sum / weight_sum + _terrain_relief(world_position, blended_distance)


# The continuous grid sits below the exact verge in their overlap. At the outer
# ring the verge is 10 cm below the shared height and the grid another 8 cm
# below that, covering interpolation error without a skirt or omitted cells.
func terrain_height_at(world_position: Vector3) -> float:
    var height: float = _continuous_terrain_height(world_position)
    var blend: float = _smooth01((_last_terrain_distance - TERRAIN_BLEND_START) / (TERRAIN_BLEND_END - TERRAIN_BLEND_START))
    var near_offset: float = maxf(TERRAIN_NEAR_OFFSET, _last_terrain_crest + 1.0)
    return height - lerpf(near_offset, TERRAIN_FAR_OFFSET, blend)


func _terrain_color(world_position: Vector3, height: float) -> Color:
    var variation: float = 0.5 + 0.25 * sin(world_position.x * 0.037 + world_position.z * 0.023) \
        + 0.25 * sin(world_position.x * 0.017 - world_position.z * 0.031)
    match track_type:
        TrackType.CANYON:
            var color: Color = Color("a86f45").lerp(Color("d09a68"), variation * 0.22)
            return color.lerp(Color("e0b47e"), clampf((height - 35.0) / 35.0, 0.0, 0.20))
        TrackType.RALLY:
            return Color("405f3a").lerp(Color("6f8b4d"), variation * 0.22)
        _:
            var color: Color = Color("3f7f3f").lerp(Color("6f9f5f"), variation * 0.24)
            return color.lerp(Color("a7b8a5"), clampf((height - 35.0) / 30.0, 0.0, 0.25))


func _far_terrain_color() -> Color:
    return _terrain_color(Vector3.ZERO, TERRAIN_BASE_Y)


func _build_rolling_terrain() -> void:
    _ensure_terrain_centers()
    if _centers.is_empty():
        _build_center_points()
    var min_x: float = _centers[0].x
    var max_x: float = min_x
    var min_z: float = _centers[0].z
    var max_z: float = min_z
    for center in _centers:
        min_x = minf(min_x, center.x)
        max_x = maxf(max_x, center.x)
        min_z = minf(min_z, center.z)
        max_z = maxf(max_z, center.z)
    var origin: Vector3 = Vector3(min_x - TERRAIN_MARGIN, 0.0, min_z - TERRAIN_MARGIN)
    var columns: int = ceili((max_x - min_x + TERRAIN_MARGIN * 2.0) / TERRAIN_GRID_STEP) + 1
    var rows: int = ceili((max_z - min_z + TERRAIN_MARGIN * 2.0) / TERRAIN_GRID_STEP) + 1
    var vertices: PackedVector3Array = PackedVector3Array()
    var colors: PackedColorArray = PackedColorArray()
    var indices: PackedInt32Array = PackedInt32Array()
    for row in range(rows):
        for column in range(columns):
            var world: Vector3 = origin + Vector3(float(column) * TERRAIN_GRID_STEP, 0.0, float(row) * TERRAIN_GRID_STEP)
            var height: float = terrain_height_at(world)
            world.y = height
            vertices.append(world)
            var color: Color = _terrain_color(world, height)
            var far_blend: float = _smooth01((_last_terrain_distance - 70.0) / 35.0)
            colors.append(color.lerp(_far_terrain_color(), far_blend))
    for row in range(rows - 1):
        for column in range(columns - 1):
            var a: int = row * columns + column
            var b: int = a + 1
            var c: int = a + columns
            var d: int = c + 1
            indices.append(a)
            indices.append(c)
            indices.append(b)
            indices.append(b)
            indices.append(c)
            indices.append(d)

    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = Color.WHITE
    material.vertex_color_use_as_albedo = true
    material.roughness = 1.0
    material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
    material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    var tool: SurfaceTool = SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    tool.set_smooth_group(0)
    for index in range(vertices.size()):
        tool.set_color(colors[index])
        tool.add_vertex(vertices[index])
    for index in indices:
        tool.add_index(index)
    tool.generate_normals()
    var mesh: ArrayMesh = tool.commit()
    mesh.surface_set_material(0, material)
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = "RollingTerrain"
    instance.mesh = mesh
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)
    _add_collision(vertices, indices, "RollingTerrainCollision")
    _build_outer_ground(origin, columns, rows)


func _build_outer_ground(origin: Vector3, columns: int, rows: int) -> void:
    var min_x: float = origin.x
    var min_z: float = origin.z
    var max_x: float = origin.x + float(columns - 1) * TERRAIN_GRID_STEP
    var max_z: float = origin.z + float(rows - 1) * TERRAIN_GRID_STEP
    var height: float = TERRAIN_BASE_Y - TERRAIN_FAR_OFFSET
    var extent: float = 2000.0
    var quads: Array[PackedVector3Array] = [
        PackedVector3Array([Vector3(min_x, height, -extent), Vector3(-extent, height, -extent), Vector3(-extent, height, extent), Vector3(min_x, height, extent)]),
        PackedVector3Array([Vector3(max_x, height, -extent), Vector3(extent, height, -extent), Vector3(extent, height, extent), Vector3(max_x, height, extent)]),
        PackedVector3Array([Vector3(min_x, height, -extent), Vector3(max_x, height, -extent), Vector3(max_x, height, min_z), Vector3(min_x, height, min_z)]),
        PackedVector3Array([Vector3(min_x, height, max_z), Vector3(max_x, height, max_z), Vector3(max_x, height, extent), Vector3(min_x, height, extent)]),
    ]
    var vertices: PackedVector3Array = PackedVector3Array()
    var normals: PackedVector3Array = PackedVector3Array()
    var indices: PackedInt32Array = PackedInt32Array()
    for quad in quads:
        var offset: int = vertices.size()
        vertices.append_array(quad)
        for corner in range(4):
            normals.append(Vector3.UP)
        var face_normal: Vector3 = (quad[1] - quad[0]).cross(quad[2] - quad[0])
        if face_normal.y >= 0.0:
            indices.append_array(PackedInt32Array([offset, offset + 2, offset + 1, offset, offset + 3, offset + 2]))
        else:
            indices.append_array(PackedInt32Array([offset, offset + 1, offset + 2, offset, offset + 2, offset + 3]))
    var colors: PackedColorArray = PackedColorArray()
    for index in range(vertices.size()):
        colors.append(_far_terrain_color())
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_COLOR] = colors
    arrays[Mesh.ARRAY_INDEX] = indices
    var mesh: ArrayMesh = ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = Color.WHITE
    material.vertex_color_use_as_albedo = true
    material.roughness = 1.0
    material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
    material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
    material.cull_mode = BaseMaterial3D.CULL_BACK
    mesh.surface_set_material(0, material)
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = "OuterGround"
    instance.mesh = mesh
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)
    _add_collision(vertices, indices, "OuterGroundCollision")


func _build_natural_containment() -> void:
    _build_rolling_terrain()
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = Color.WHITE
    material.vertex_color_use_as_albedo = true
    material.roughness = 1.0
    material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
    material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    var stride: int = SEGMENTS + 1
    for side in [-1.0, 1.0]:
        var vertices: PackedVector3Array = PackedVector3Array()
        var colors: PackedColorArray = PackedColorArray()
        var indices: PackedInt32Array = PackedInt32Array()
        for ring in range(VERGE_DISTANCES.size()):
            var distance: float = float(VERGE_DISTANCES[ring])
            for i in range(stride):
                var progress: float = float(i) / float(SEGMENTS)
                var point: Vector3 = verge_point(progress, side, distance)
                vertices.append(point)
                var color: Color = _terrain_color(point, point.y)
                var variation: float = 0.96 + 0.04 * sin(progress * TAU * 17.0 + side * 2.0 + distance * 0.15)
                colors.append(Color(color.r * variation, color.g * variation, color.b * variation, color.a))
        for ring in range(VERGE_DISTANCES.size() - 1):
            for i in range(SEGMENTS):
                var a: int = ring * stride + i
                var b: int = a + 1
                var c: int = a + stride
                var d: int = c + 1
                if side > 0.0:
                    indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
                else:
                    indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
        var collision_name: String = "NaturalVergeCollisionLeft" if side < 0.0 else "NaturalVergeCollisionRight"
        _add_collision(vertices, indices, collision_name)

        var tool: SurfaceTool = SurfaceTool.new()
        tool.begin(Mesh.PRIMITIVE_TRIANGLES)
        tool.set_smooth_group(0)
        for index in range(vertices.size()):
            tool.set_color(colors[index])
            tool.add_vertex(vertices[index])
        for index in indices:
            tool.add_index(index)
        tool.generate_normals()
        var mesh: ArrayMesh = tool.commit()
        mesh.surface_set_material(0, material)
        var instance: MeshInstance3D = MeshInstance3D.new()
        instance.name = "NaturalVergeLeft" if side < 0.0 else "NaturalVergeRight"
        instance.mesh = mesh
        instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(instance)


func _add_mesh(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, material: Material, mesh_name: String) -> void:
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_INDEX] = indices

    var mesh: ArrayMesh = ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    mesh.surface_set_material(0, material)

    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = mesh_name
    instance.mesh = mesh
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)


func _add_collision(vertices: PackedVector3Array, indices: PackedInt32Array, collision_name: String) -> void:
    var faces: PackedVector3Array = PackedVector3Array()
    for index in indices:
        faces.append(vertices[index])

    var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
    shape.set_faces(faces)
    shape.backface_collision = true

    var body: StaticBody3D = StaticBody3D.new()
    body.name = collision_name
    var collision: CollisionShape3D = CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)
    add_child(body)


func _build_start_line(line_color: Color) -> void:
    var center: Vector3 = center_at(0.0)
    var lateral: Vector3 = normal_at(0.0)
    var tangent: Vector3 = tangent_at(0.0)
    var surface_normal: Vector3 = surface_normal_at(0.0)
    var rotation_basis: Basis = Basis(lateral, surface_normal, tangent)
    var white: StandardMaterial3D = _make_material(line_color, 0.9)
    var black: StandardMaterial3D = _make_material(Color("20242a"), 0.9)
    var columns: int = 10
    var rows: int = 2
    var tile_width: float = track_width / float(columns)
    var tile_length: float = 1.0

    for row in range(rows):
        for column in range(columns):
            var tile: MeshInstance3D = MeshInstance3D.new()
            var box: BoxMesh = BoxMesh.new()
            box.size = Vector3(tile_width, 0.035, tile_length)
            tile.mesh = box
            tile.material_override = white if (row + column) % 2 == 0 else black
            tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

            var across: float = (float(column) - float(columns - 1) * 0.5) * tile_width
            var along: float = (float(row) - float(rows - 1) * 0.5) * tile_length
            var tile_position: Vector3 = center + lateral * across + tangent * along + surface_normal * 0.06
            tile.transform = Transform3D(rotation_basis, tile_position)
            add_child(tile)
