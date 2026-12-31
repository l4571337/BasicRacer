class_name RaceTrack
extends Node3D

enum TrackType { ALPINE, CANYON, RALLY }

const TRACK_COUNT: int = 3
const SEGMENTS: int = 512
const START_PROGRESS: float = 0.025
const GROUND_Y: float = -1.0
const BARRIER_OFFSET: float = 0.65
const BARRIER_COLLISION_OFFSET: float = 0.25
const BARRIER_COLLISION_HEIGHT: float = 2.2
const JUMP_COLLISION_HEIGHT: float = 5.0
const JUMP_RUNOUT_LENGTH: float = 45.0
const RALLY_JUMP_DEFINITIONS = [
    {"start": 0.405, "length": 7.0, "height": 0.95},
    {"start": 0.565, "length": 7.0, "height": 0.95},
]

var track_type: int = TrackType.ALPINE
var track_width: float = 11.0
var loose_surface: bool = false
var _centers: PackedVector3Array = PackedVector3Array()
var _jump_zones: Array[Dictionary] = []


static func get_track_name(type: int) -> String:
    match type:
        TrackType.CANYON:
            return "Canyon Sprint"
        TrackType.RALLY:
            return "Rally Valley"
        _:
            return "Alpine Ring"


static func get_track_description(type: int) -> String:
    match type:
        TrackType.CANYON:
            return "Race - desert elevation"
        TrackType.RALLY:
            return "Offroad - dirt and jumps"
        _:
            return "Race - alpine elevation"


static func is_offroad(type: int) -> bool:
    return type == TrackType.RALLY


func _ready() -> void:
    _configure_surface()
    _build_center_points()
    _configure_jumps()
    _build_track_meshes()
    _build_embankments()
    _build_guardrails()
    _build_jumps()


func center_at(progress: float) -> Vector3:
    var angle: float = progress * TAU
    match track_type:
        TrackType.CANYON:
            var canyon_x: float = 165.0 * cos(angle) + 20.0 * cos(3.0 * angle)
            var canyon_z: float = 120.0 * sin(angle) + 20.0 * sin(2.0 * angle)
            var canyon_y: float = 3.0 + 12.0 * (1.0 - cos(angle)) + 6.0 * (1.0 - cos(3.0 * angle))
            return Vector3(canyon_x, canyon_y, canyon_z)
        TrackType.RALLY:
            var rally_x: float = 140.0 * cos(angle) + 20.0 * cos(2.0 * angle)
            var rally_z: float = 115.0 * sin(angle) + 15.0 * sin(3.0 * angle)
            var rally_y: float = 1.0 + 4.0 * (1.0 - cos(2.0 * angle)) + 2.0 * (1.0 - cos(5.0 * angle)) + 0.6 * (1.0 - cos(11.0 * angle))
            return Vector3(rally_x, rally_y, rally_z)
        _:
            var alpine_x: float = 155.0 * cos(angle) + 20.0 * sin(2.0 * angle)
            var alpine_z: float = 110.0 * sin(angle) + 15.0 * sin(3.0 * angle)
            var alpine_y: float = 2.0 + 10.0 * (1.0 - cos(2.0 * angle)) + 5.0 * (1.0 - cos(3.0 * angle))
            return Vector3(alpine_x, alpine_y, alpine_z)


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
    var length: float = 0.0
    for i in range(SEGMENTS):
        length += _centers[i].distance_to(_centers[(i + 1) % SEGMENTS])
    return length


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


func _collision_height_at(progress: float) -> float:
    for zone in _jump_zones:
        if progress >= float(zone["clearance_start"]) and progress <= float(zone["runout_end"]):
            return JUMP_COLLISION_HEIGHT
    return BARRIER_COLLISION_HEIGHT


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


func _build_embankments() -> void:
    var earth_color: Color = Color("426b3d")
    match track_type:
        TrackType.CANYON:
            earth_color = Color("9b6545")
        TrackType.RALLY:
            earth_color = Color("5d4932")
    var material: StandardMaterial3D = _make_material(earth_color, 1.0)

    for side in [-1.0, 1.0]:
        var vertices: PackedVector3Array = PackedVector3Array()
        var normals: PackedVector3Array = PackedVector3Array()
        var indices: PackedInt32Array = PackedInt32Array()
        for i in range(SEGMENTS + 1):
            var progress: float = float(i) / float(SEGMENTS)
            var lateral: Vector3 = normal_at(progress) * side
            var top: Vector3 = center_at(progress) + lateral * track_width * 0.5
            var bottom: Vector3 = Vector3(top.x, GROUND_Y, top.z)
            vertices.append(top)
            vertices.append(bottom)
            normals.append(lateral)
            normals.append(lateral)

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
        _add_mesh(vertices, normals, indices, material, "TrackEmbankment")


func _build_guardrails() -> void:
    var wall_color: Color = Color("e8edf2")
    var rail_color: Color = Color("d94b3d")
    var shoulder_color: Color = Color("426b3d")
    match track_type:
        TrackType.CANYON:
            wall_color = Color("f2c14e")
            rail_color = Color("9b6545")
            shoulder_color = Color("9b6545")
        TrackType.RALLY:
            wall_color = Color("e8d8b0")
            rail_color = Color("d94b3d")
            shoulder_color = Color("5d4932")

    var wall_material: StandardMaterial3D = _make_material(wall_color, 0.9)
    var rail_material: StandardMaterial3D = _make_material(rail_color, 0.85)
    var shoulder_material: StandardMaterial3D = _make_material(shoulder_color, 1.0)
    var post_transforms: Array = []

    for side in [-1.0, 1.0]:
        var shoulder_offset: float = side * (track_width * 0.5 + BARRIER_OFFSET * 0.5)
        _add_ring(shoulder_offset, BARRIER_OFFSET, 0.0, shoulder_material)

        var wall: Dictionary = _make_barrier_strip(side, BARRIER_OFFSET, -0.12, 0.72)
        _add_mesh(wall.vertices, wall.normals, wall.indices, wall_material, "GuardrailWall")
        var rail: Dictionary = _make_barrier_strip(side, BARRIER_OFFSET, 0.72, 0.94)
        _add_mesh(rail.vertices, rail.normals, rail.indices, rail_material, "GuardrailRail")

        var collision: Dictionary = _make_barrier_strip(
            side,
            BARRIER_COLLISION_OFFSET,
            -0.35,
            BARRIER_COLLISION_HEIGHT,
            true
        )
        var collision_name: String = "GuardrailCollisionLeft" if side < 0.0 else "GuardrailCollisionRight"
        _add_collision(collision.vertices, collision.indices, collision_name)

        for i in range(0, SEGMENTS, 16):
            var progress: float = float(i) / float(SEGMENTS)
            var lateral: Vector3 = normal_at(progress)
            var surface_normal: Vector3 = surface_normal_at(progress)
            var tangent: Vector3 = tangent_at(progress)
            var basis: Basis = Basis(lateral, surface_normal, tangent)
            var offset: float = side * (track_width * 0.5 + BARRIER_OFFSET)
            var position: Vector3 = center_at(progress) + lateral * offset + surface_normal * 0.46
            post_transforms.append(Transform3D(basis, position))

    _add_guardrail_posts(post_transforms, rail_material)


func _make_barrier_strip(
    side: float,
    offset: float,
    bottom_height: float,
    top_height: float,
    jump_clearance: bool = false
) -> Dictionary:
    var vertices: PackedVector3Array = PackedVector3Array()
    var normals: PackedVector3Array = PackedVector3Array()
    var indices: PackedInt32Array = PackedInt32Array()

    for i in range(SEGMENTS + 1):
        var progress: float = float(i) / float(SEGMENTS)
        var lateral: Vector3 = normal_at(progress) * side
        var surface_normal: Vector3 = surface_normal_at(progress)
        var tangent: Vector3 = tangent_at(progress)
        var edge: Vector3 = center_at(progress) + lateral * (track_width * 0.5 + offset)
        var inward: Vector3 = tangent.cross(surface_normal).normalized() * side
        var upper_height: float = _collision_height_at(progress) if jump_clearance else top_height
        vertices.append(edge + surface_normal * bottom_height)
        vertices.append(edge + surface_normal * upper_height)
        normals.append(inward)
        normals.append(inward)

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

    return {"vertices": vertices, "normals": normals, "indices": indices}


func _add_guardrail_posts(transforms: Array, material: Material) -> void:
    var box: BoxMesh = BoxMesh.new()
    box.size = Vector3(0.18, 1.12, 0.26)
    var multimesh: MultiMesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.mesh = box
    multimesh.instance_count = transforms.size()
    for i in range(transforms.size()):
        multimesh.set_instance_transform(i, transforms[i])

    var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
    instance.name = "GuardrailPosts"
    instance.multimesh = multimesh
    instance.material_override = material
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
