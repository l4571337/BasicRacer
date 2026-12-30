class_name RaceTrack
extends Node3D

enum TrackType { OVAL, TRI_OVAL, S_CIRCUIT }

const TRACK_COUNT: int = 3
const TRACK_WIDTH: float = 10.0
const SEGMENTS: int = 256
const START_PROGRESS: float = 0.025

var track_type: int = TrackType.OVAL
var _centers: PackedVector3Array = PackedVector3Array()


static func get_track_name(type: int) -> String:
    match type:
        TrackType.TRI_OVAL:
            return "Tri-Oval"
        TrackType.S_CIRCUIT:
            return "S-Circuit"
        _:
            return "Oval"


static func get_track_description(type: int) -> String:
    match type:
        TrackType.TRI_OVAL:
            return "Medium - three flowing corners"
        TrackType.S_CIRCUIT:
            return "Hard - linked S-bends"
        _:
            return "Easy - wide sweeping turns"


func _ready() -> void:
    _build_center_points()
    _build_track_meshes()


func center_at(progress: float) -> Vector3:
    var angle: float = progress * TAU
    match track_type:
        TrackType.TRI_OVAL:
            var radius: float = 1.0 + 0.14 * cos(3.0 * angle)
            return Vector3(26.0 * radius * cos(angle), 0.0, 19.0 * radius * sin(angle))
        TrackType.S_CIRCUIT:
            return Vector3(30.0 * cos(angle) + 2.5 * sin(2.0 * angle), 0.0, 18.0 * sin(angle) + 3.5 * sin(3.0 * angle))
        _:
            return Vector3(28.0 * cos(angle), 0.0, 18.0 * sin(angle))


func tangent_at(progress: float) -> Vector3:
    var epsilon: float = 0.0005
    return (center_at(progress + epsilon) - center_at(progress - epsilon)).normalized()


func normal_at(progress: float) -> Vector3:
    var tangent: Vector3 = tangent_at(progress)
    return Vector3(tangent.z, 0.0, -tangent.x).normalized()


func get_start_transform() -> Transform3D:
    var tangent: Vector3 = tangent_at(START_PROGRESS)
    var yaw: float = atan2(-tangent.x, -tangent.z)
    var start_position: Vector3 = center_at(START_PROGRESS) + Vector3.UP * 0.05
    return Transform3D(Basis(Vector3.UP, yaw), start_position)


func get_track_info(world_position: Vector3) -> Dictionary:
    if _centers.is_empty():
        _build_center_points()

    var point: Vector3 = Vector3(world_position.x, 0.0, world_position.z)
    var best_distance: float = INF
    var best_progress: float = 0.0

    for i in range(SEGMENTS):
        var a: Vector3 = _centers[i]
        var b: Vector3 = _centers[(i + 1) % SEGMENTS]
        var segment: Vector3 = b - a
        var projection: float = clampf((point - a).dot(segment) / segment.length_squared(), 0.0, 1.0)
        var closest: Vector3 = a + segment * projection
        var distance_squared: float = point.distance_squared_to(closest)

        if distance_squared < best_distance:
            best_distance = distance_squared
            best_progress = (float(i) + projection) / float(SEGMENTS)

    return {
        "progress": best_progress,
        "distance": sqrt(best_distance),
    }


func is_on_track(world_position: Vector3) -> bool:
    return float(get_track_info(world_position).distance) <= TRACK_WIDTH * 0.5


func _build_center_points() -> void:
    _centers.clear()
    for i in range(SEGMENTS):
        _centers.append(center_at(float(i) / float(SEGMENTS)))


func _build_track_meshes() -> void:
    var asphalt: StandardMaterial3D = _make_material(Color("30343b"), 0.95)
    _add_ring(0.0, TRACK_WIDTH, 0.015, asphalt)

    var line_material: StandardMaterial3D = _make_material(Color("e8e8e8"), 0.9)
    _add_ring(-TRACK_WIDTH * 0.5 + 0.25, 0.18, 0.03, line_material)
    _add_ring(TRACK_WIDTH * 0.5 - 0.25, 0.18, 0.03, line_material)
    _build_start_line()


func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    return material


func _add_ring(offset: float, width: float, height: float, material: Material) -> void:
    var vertices: PackedVector3Array = PackedVector3Array()
    var normals: PackedVector3Array = PackedVector3Array()
    var indices: PackedInt32Array = PackedInt32Array()

    for i in range(SEGMENTS + 1):
        var progress: float = float(i) / float(SEGMENTS)
        var normal: Vector3 = normal_at(progress)
        var center: Vector3 = center_at(progress) + normal * offset
        var left: Vector3 = center - normal * width * 0.5
        var right: Vector3 = center + normal * width * 0.5
        left.y = height
        right.y = height
        vertices.append(left)
        vertices.append(right)
        normals.append(Vector3.UP)
        normals.append(Vector3.UP)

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

    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_INDEX] = indices

    var mesh: ArrayMesh = ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    mesh.surface_set_material(0, material)

    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.mesh = mesh
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)


func _build_start_line() -> void:
    var center: Vector3 = center_at(0.0)
    var normal: Vector3 = normal_at(0.0)
    var tangent: Vector3 = tangent_at(0.0)
    var rotation_basis: Basis = Basis(normal, Vector3.UP, tangent)
    var white: StandardMaterial3D = _make_material(Color("f4f4f4"), 0.9)
    var black: StandardMaterial3D = _make_material(Color("20242a"), 0.9)
    var columns: int = 10
    var rows: int = 2
    var tile_width: float = TRACK_WIDTH / float(columns)
    var tile_length: float = 0.65

    for row in range(rows):
        for column in range(columns):
            var tile: MeshInstance3D = MeshInstance3D.new()
            var box: BoxMesh = BoxMesh.new()
            box.size = Vector3(tile_width, 0.025, tile_length)
            tile.mesh = box
            tile.material_override = white if (row + column) % 2 == 0 else black
            tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

            var across: float = (float(column) - float(columns - 1) * 0.5) * tile_width
            var along: float = (float(row) - float(rows - 1) * 0.5) * tile_length
            var tile_position: Vector3 = center + normal * across + tangent * along + Vector3.UP * 0.045
            tile.transform = Transform3D(rotation_basis, tile_position)
            add_child(tile)
