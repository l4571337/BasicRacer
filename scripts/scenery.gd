class_name ComicScenery
extends Node3D

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
    _rng.seed = 92821
    _build_hills()
    _build_trees()
    _build_rocks()
    _build_flowers()
    _build_clouds()


func _build_hills() -> void:
    var transforms: Array = []
    var colors: Array = []
    var palette: Array[Color] = [Color("4f7f3f"), Color("5f8f4f"), Color("6f9f5f"), Color("3f6f4f")]

    for i in range(36):
        var angle: float = TAU * float(i) / 36.0 + _rng.randf_range(-0.04, 0.04)
        var radius: float = _rng.randf_range(82.0, 105.0)
        var height: float = _rng.randf_range(16.0, 26.0)
        var width: float = _rng.randf_range(20.0, 32.0)
        var position: Vector3 = Vector3(cos(angle) * radius, -height * 0.35, sin(angle) * radius)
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
    var palette: Array[Color] = [Color("2f7f20"), Color("3f8f28"), Color("4f9f30"), Color("2f6f30")]

    for i in range(64):
        var position: Vector3 = _ring_position(48.0, 72.0)
        var size: float = _rng.randf_range(0.75, 1.35)
        var rotation: float = _rng.randf_range(0.0, TAU)
        var color: Color = palette[_rng.randi_range(0, palette.size() - 1)]

        trunk_transforms.append(_transform(position + Vector3.UP * 1.2 * size, Vector3.ONE * size, rotation))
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

    var canopies: MultiMeshInstance3D = _add_multimesh(
        _sphere_mesh(12, 6),
        _toon_material(Color.WHITE, true),
        canopy_transforms,
        canopy_colors,
        true
    )
    canopies.name = "RoundTreeCanopies"


func _build_rocks() -> void:
    var transforms: Array = []
    var colors: Array = []
    var palette: Array[Color] = [Color("9aa7b5"), Color("b5a7c9"), Color("8d9b8a")]

    for i in range(24):
        var position: Vector3 = _ring_position(44.0, 70.0)
        var size: float = _rng.randf_range(0.6, 1.8)
        position.y = 0.35 * size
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

    for i in range(90):
        var position: Vector3 = _ring_position(42.0, 70.0)
        var size: float = _rng.randf_range(0.7, 1.3)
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
        center.y = _rng.randf_range(26.0, 38.0)
        for puff in range(4):
            var offset: Vector3 = Vector3(
                (float(puff) - 1.5) * 3.2 + _rng.randf_range(-0.5, 0.5),
                _rng.randf_range(-0.4, 0.8),
                _rng.randf_range(-1.0, 1.0)
            )
            var scale: Vector3 = Vector3(
                _rng.randf_range(3.5, 5.5),
                _rng.randf_range(1.5, 2.4),
                _rng.randf_range(2.0, 3.2)
            )
            transforms.append(_transform(center + offset, scale, _rng.randf_range(0.0, TAU)))

    var clouds: MultiMeshInstance3D = _add_multimesh(
        _sphere_mesh(12, 6),
        _toon_material(Color("fffdf4"), false, true),
        transforms
    )
    clouds.name = "PuffyClouds"


func _ring_position(minimum_radius: float, maximum_radius: float) -> Vector3:
    var angle: float = _rng.randf_range(0.0, TAU)
    var radius: float = sqrt(_rng.randf_range(
        minimum_radius * minimum_radius,
        maximum_radius * maximum_radius
    ))
    return Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)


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
