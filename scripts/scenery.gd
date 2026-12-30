class_name ComicScenery
extends Node3D

const WORLD_SCALE: float = 4.0

var track_type: int = RaceTrack.TrackType.ALPINE
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
    _rebuild()


func set_track_type(type: int) -> void:
    if type == track_type and get_child_count() > 0:
        return
    track_type = type
    for child in get_children():
        remove_child(child)
        child.queue_free()
    _rebuild()


func _rebuild() -> void:
    _rng.seed = 92821 + track_type * 997
    _build_hills()
    if track_type == RaceTrack.TrackType.CANYON:
        _build_cacti()
    else:
        _build_trees()
    _build_rocks()
    if track_type != RaceTrack.TrackType.CANYON:
        _build_flowers()
    _build_clouds()


func _build_hills() -> void:
    var transforms: Array = []
    var colors: Array = []
    var palette: Array[Color] = [Color("4f7f3f"), Color("5f8f4f"), Color("6f9f5f"), Color("3f6f4f")]
    var size_multiplier: float = 2.4
    if track_type == RaceTrack.TrackType.CANYON:
        palette = [Color("a86f45"), Color("c18a5a"), Color("8f5f42"), Color("d09a68")]
        size_multiplier = 3.2
    elif track_type == RaceTrack.TrackType.RALLY:
        palette = [Color("355f3d"), Color("476f45"), Color("567a4a"), Color("2f5538")]
        size_multiplier = 2.0

    for i in range(36):
        var angle: float = TAU * float(i) / 36.0 + _rng.randf_range(-0.04, 0.04)
        var radius: float = _rng.randf_range(82.0, 105.0) * WORLD_SCALE
        var height: float = _rng.randf_range(16.0, 26.0) * size_multiplier
        var width: float = _rng.randf_range(20.0, 32.0) * size_multiplier
        var position: Vector3 = Vector3(cos(angle) * radius, RaceTrack.GROUND_Y - height * 0.35, sin(angle) * radius)
        var scale: Vector3 = Vector3(width, height, width * _rng.randf_range(0.8, 1.2))
        transforms.append(_transform(position, scale, angle))
        colors.append(palette[_rng.randi_range(0, palette.size() - 1)])

    var hills: MultiMeshInstance3D = _add_multimesh(
        _sphere_mesh(12, 6),
        _toon_material(Color.WHITE, true),
        transforms,
        colors
    )
    hills.name = "RoundedHills"


func _build_trees() -> void:
    var trunk_transforms: Array = []
    var canopy_transforms: Array = []
    var canopy_colors: Array = []
    var palette: Array[Color] = [Color("2f6f30"), Color("3f7f28"), Color("4f8f30"), Color("2f5f30")]
    var count: int = 72
    if track_type == RaceTrack.TrackType.RALLY:
        palette = [Color("2f6f30"), Color("3f7f28"), Color("4f8f30"), Color("285f38")]
        count = 88

    for i in range(count):
        var position: Vector3 = _ring_position(48.0, 72.0)
        var size: float = _rng.randf_range(1.4, 2.2)
        var rotation: float = _rng.randf_range(0.0, TAU)
        var color: Color = palette[_rng.randi_range(0, palette.size() - 1)]
        trunk_transforms.append(_transform(position + Vector3.UP * 1.2 * size, Vector3.ONE * size, rotation))

        if track_type == RaceTrack.TrackType.ALPINE:
            canopy_transforms.append(_transform(position + Vector3.UP * 3.0 * size, Vector3.ONE * size, rotation))
            canopy_transforms.append(_transform(position + Vector3.UP * 4.5 * size, Vector3.ONE * size * 0.75, rotation))
            canopy_colors.append(color)
            canopy_colors.append(color.lightened(0.08))
        else:
            canopy_transforms.append(_transform(
                position + Vector3.UP * 3.5 * size,
                Vector3(1.8 * size, 2.0 * size, 1.8 * size),
                rotation
            ))
            canopy_colors.append(color)
            canopy_transforms.append(_transform(
                position + Vector3(0.9 * size, 3.9 * size, 0.2 * size),
                Vector3(1.2 * size, 1.3 * size, 1.2 * size),
                rotation
            ))
            canopy_colors.append(color.lightened(0.08))

    var trunk_mesh: CylinderMesh = CylinderMesh.new()
    trunk_mesh.top_radius = 0.35
    trunk_mesh.bottom_radius = 0.45
    trunk_mesh.height = 2.4
    trunk_mesh.radial_segments = 8
    trunk_mesh.rings = 1

    var trunks: MultiMeshInstance3D = _add_multimesh(
        trunk_mesh,
        _toon_material(Color("8b5a2b")),
        trunk_transforms,
        [],
        true
    )
    trunks.name = "TreeTrunks"

    var canopy_mesh: Mesh = _sphere_mesh(12, 6)
    if track_type == RaceTrack.TrackType.ALPINE:
        var pine_mesh: CylinderMesh = CylinderMesh.new()
        pine_mesh.top_radius = 0.0
        pine_mesh.bottom_radius = 1.8
        pine_mesh.height = 3.6
        pine_mesh.radial_segments = 10
        pine_mesh.rings = 1
        canopy_mesh = pine_mesh

    var canopies: MultiMeshInstance3D = _add_multimesh(
        canopy_mesh,
        _toon_material(Color.WHITE, true),
        canopy_transforms,
        canopy_colors,
        true
    )
    canopies.name = "TreeCanopies"


func _build_cacti() -> void:
    var trunk_transforms: Array = []
    var arm_transforms: Array = []
    for i in range(28):
        var position: Vector3 = _ring_position(50.0, 75.0)
        var size: float = _rng.randf_range(1.5, 2.8)
        var rotation: float = _rng.randf_range(0.0, TAU)
        trunk_transforms.append(_transform(position + Vector3.UP * 2.0 * size, Vector3.ONE * size, rotation))
        for side in [-1.0, 1.0]:
            var arm_basis: Basis = Basis(Vector3.BACK, PI * 0.5).scaled(Vector3.ONE * size)
            var arm_position: Vector3 = position + Vector3(side * 0.65 * size, 2.4 * size, 0.0)
            arm_transforms.append(Transform3D(arm_basis, arm_position))
            arm_transforms.append(_transform(
                position + Vector3(side * 1.1 * size, 3.0 * size, 0.0),
                Vector3.ONE * size * 0.8,
                rotation
            ))

    var trunk_mesh: CylinderMesh = CylinderMesh.new()
    trunk_mesh.top_radius = 0.35
    trunk_mesh.bottom_radius = 0.35
    trunk_mesh.height = 4.0
    trunk_mesh.radial_segments = 8
    trunk_mesh.rings = 1
    var trunks: MultiMeshInstance3D = _add_multimesh(
        trunk_mesh,
        _toon_material(Color("4f8f5f")),
        trunk_transforms,
        [],
        true
    )
    trunks.name = "CactusTrunks"

    var arm_mesh: CylinderMesh = CylinderMesh.new()
    arm_mesh.top_radius = 0.25
    arm_mesh.bottom_radius = 0.25
    arm_mesh.height = 1.4
    arm_mesh.radial_segments = 8
    arm_mesh.rings = 1
    var arms: MultiMeshInstance3D = _add_multimesh(
        arm_mesh,
        _toon_material(Color("4f8f5f")),
        arm_transforms,
        [],
        true
    )
    arms.name = "CactusArms"


func _build_rocks() -> void:
    var transforms: Array = []
    var colors: Array = []
    var palette: Array[Color] = [Color("9aa7b5"), Color("b5a7c9"), Color("8d9b8a")]
    var count: int = 30
    var size_multiplier: float = 2.0
    if track_type == RaceTrack.TrackType.CANYON:
        palette = [Color("b87345"), Color("d09a68"), Color("8f5f42")]
        count = 45
        size_multiplier = 3.5
    elif track_type == RaceTrack.TrackType.RALLY:
        palette = [Color("7f8b82"), Color("9a8f7d"), Color("6f7f73")]
        count = 28
        size_multiplier = 2.2

    for i in range(count):
        var position: Vector3 = _ring_position(44.0, 70.0)
        var size: float = _rng.randf_range(0.6, 1.8) * size_multiplier
        position.y += 0.35 * size
        transforms.append(_transform(
            position,
            Vector3(1.4 * size, 0.9 * size, 1.1 * size),
            _rng.randf_range(0.0, TAU)
        ))
        colors.append(palette[_rng.randi_range(0, palette.size() - 1)])

    var rocks: MultiMeshInstance3D = _add_multimesh(
        _sphere_mesh(8, 4),
        _toon_material(Color.WHITE, true),
        transforms,
        colors,
        true
    )
    rocks.name = "ComicRocks"


func _build_flowers() -> void:
    var stem_transforms: Array = []
    var blossom_transforms: Array = []
    var blossom_colors: Array = []
    var palette: Array[Color] = [Color("ff7bac"), Color("ffd95a"), Color("fff4e0"), Color("b892ff")]
    var count: int = 70
    if track_type == RaceTrack.TrackType.RALLY:
        palette = [Color("ffd95a"), Color("fff4e0"), Color("b892ff")]
        count = 90

    for i in range(count):
        var position: Vector3 = _ring_position(42.0, 70.0)
        var size: float = _rng.randf_range(1.2, 2.0)
        stem_transforms.append(_transform(position + Vector3.UP * 0.25 * size, Vector3.ONE * size))
        blossom_transforms.append(_transform(position + Vector3.UP * 0.55 * size, Vector3.ONE * size))
        blossom_colors.append(palette[_rng.randi_range(0, palette.size() - 1)])

    var stem_mesh: CylinderMesh = CylinderMesh.new()
    stem_mesh.top_radius = 0.035
    stem_mesh.bottom_radius = 0.035
    stem_mesh.height = 0.5
    stem_mesh.radial_segments = 6
    stem_mesh.rings = 1
    var stems: MultiMeshInstance3D = _add_multimesh(
        stem_mesh,
        _toon_material(Color("3d8b40")),
        stem_transforms
    )
    stems.name = "FlowerStems"

    var blossoms: MultiMeshInstance3D = _add_multimesh(
        _sphere_mesh(6, 3, 0.22),
        _toon_material(Color.WHITE, true),
        blossom_transforms,
        blossom_colors
    )
    blossoms.name = "ColorfulFlowers"


func _build_clouds() -> void:
    var transforms: Array = []
    for i in range(12):
        var center: Vector3 = _ring_position(95.0, 150.0)
        center.y = _rng.randf_range(55.0, 85.0)
        for puff in range(4):
            var offset: Vector3 = Vector3(
                (float(puff) - 1.5) * 6.4 + _rng.randf_range(-1.0, 1.0),
                _rng.randf_range(-0.8, 1.6),
                _rng.randf_range(-2.0, 2.0)
            )
            var scale: Vector3 = Vector3(
                _rng.randf_range(7.0, 11.0),
                _rng.randf_range(3.0, 4.8),
                _rng.randf_range(4.0, 6.4)
            )
            transforms.append(_transform(center + offset, scale, _rng.randf_range(0.0, TAU)))

    var cloud_color: Color = Color("fffdf4")
    if track_type == RaceTrack.TrackType.CANYON:
        cloud_color = Color("ffe8d0")
    elif track_type == RaceTrack.TrackType.RALLY:
        cloud_color = Color("e3e8e8")
    var clouds: MultiMeshInstance3D = _add_multimesh(
        _sphere_mesh(12, 6),
        _toon_material(cloud_color, false, true),
        transforms
    )
    clouds.name = "PuffyClouds"


func _ring_position(minimum_radius: float, maximum_radius: float) -> Vector3:
    var angle: float = _rng.randf_range(0.0, TAU)
    var radius: float = sqrt(_rng.randf_range(
        minimum_radius * minimum_radius,
        maximum_radius * maximum_radius
    )) * WORLD_SCALE
    return Vector3(cos(angle) * radius, RaceTrack.GROUND_Y, sin(angle) * radius)


func _transform(position: Vector3, scale: Vector3, rotation: float = 0.0) -> Transform3D:
    var basis: Basis = Basis(Vector3.UP, rotation)
    return Transform3D(basis.scaled(scale), position)


func _sphere_mesh(segments: int, rings: int, radius: float = 1.0) -> SphereMesh:
    var mesh: SphereMesh = SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    mesh.radial_segments = segments
    mesh.rings = rings
    return mesh


func _toon_material(color: Color, instance_colors: bool = false, unshaded: bool = false) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = Color.WHITE if instance_colors else color
    material.vertex_color_use_as_albedo = instance_colors
    material.roughness = 1.0
    material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
    material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
    if unshaded:
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    return material


func _add_multimesh(
    mesh: Mesh,
    material: Material,
    transforms: Array,
    colors: Array = [],
    casts_shadow: bool = false
) -> MultiMeshInstance3D:
    var multimesh: MultiMesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.use_colors = not colors.is_empty()
    multimesh.mesh = mesh
    multimesh.instance_count = transforms.size()

    for i in range(transforms.size()):
        multimesh.set_instance_transform(i, transforms[i])
        if not colors.is_empty():
            multimesh.set_instance_color(i, colors[i])

    var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
    instance.multimesh = multimesh
    instance.material_override = material
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)
    return instance
