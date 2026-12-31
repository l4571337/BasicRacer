class_name HandlingLabTrack
extends RaceTrack

## A flat, open handling facility. It intentionally does not use the lap
## centerline pipeline: surface zones are queried directly in world space.
const ARENA_SIZE: Vector2 = Vector2(220.0, 160.0)
const ARENA_HALF_SIZE: Vector2 = Vector2(110.0, 80.0)
const START_POSITION: Vector3 = Vector3(0.0, 0.16, 66.0)

const SURFACE_ZONES = [
    {
        "kind": "sand",
        "label": "SAND",
        "hint": "SOFT / SLOW",
        "rect": Rect2(-108.0, -64.0, 32.0, 128.0),
        "color": Color("e3c47d"),
        "grip_scale": 0.62,
        "additional_drag": 2.8,
        "traction_scale": 0.55,
        "speed_scale": 0.50,
    },
    {
        "kind": "dirt",
        "label": "DIRT",
        "hint": "LOOSE GRIP",
        "rect": Rect2(-72.0, -64.0, 44.0, 128.0),
        "color": Color("a66f3f"),
        "grip_scale": 0.95,
        "additional_drag": 1.4,
        "traction_scale": 0.82,
        "speed_scale": 0.82,
    },
    {
        "kind": "asphalt",
        "label": "ASPHALT",
        "hint": "FULL GRIP",
        "rect": Rect2(-24.0, -74.0, 48.0, 148.0),
        "color": Color("3c4650"),
        "grip_scale": 1.0,
        "additional_drag": 0.0,
        "traction_scale": 1.0,
        "speed_scale": 1.0,
    },
    {
        "kind": "grass",
        "label": "GRASS",
        "hint": "HIGH DRAG",
        "rect": Rect2(28.0, -64.0, 44.0, 128.0),
        "color": Color("4f9b51"),
        "grip_scale": 0.90,
        "additional_drag": 3.0,
        "traction_scale": 0.62,
        "speed_scale": 0.58,
    },
    {
        "kind": "ice",
        "label": "ICE",
        "hint": "LOW GRIP",
        "rect": Rect2(76.0, -64.0, 32.0, 128.0),
        "color": Color("75c9e8"),
        "grip_scale": 0.24,
        "additional_drag": 0.0,
        "traction_scale": 0.32,
        "speed_scale": 1.0,
    },
]


func _ready() -> void:
    track_type = RaceTrack.TrackType.HANDLING
    track_width = ARENA_SIZE.x
    loose_surface = false
    _build_arena()
    _build_surface_zones()
    _build_perimeter()
    _build_markings()


func get_start_transform() -> Transform3D:
    return Transform3D(Basis.IDENTITY, START_POSITION)


func get_transform_at(_progress: float) -> Transform3D:
    return get_start_transform()


func center_at(_progress: float) -> Vector3:
    return Vector3.ZERO


func tangent_at(_progress: float) -> Vector3:
    return Vector3.FORWARD


func normal_at(_progress: float) -> Vector3:
    return Vector3.LEFT


func surface_normal_at(_progress: float) -> Vector3:
    return Vector3.UP


func get_length() -> float:
    return 0.0


func is_on_track(world_position: Vector3) -> bool:
    return _inside_arena(Vector2(world_position.x, world_position.z))


func get_track_info(world_position: Vector3) -> Dictionary:
    var point: Vector2 = Vector2(world_position.x, world_position.z)
    var closest: Vector2 = Vector2(
        clampf(point.x, -ARENA_HALF_SIZE.x, ARENA_HALF_SIZE.x),
        clampf(point.y, -ARENA_HALF_SIZE.y, ARENA_HALF_SIZE.y)
    )
    return {
        "progress": 0.0,
        "distance": point.distance_to(closest),
        "center": Vector3(closest.x, 0.0, closest.y),
        "normal": Vector3.UP,
        "tangent": Vector3.FORWARD,
    }


func get_surface_info(world_position: Vector3) -> Dictionary:
    var point: Vector2 = Vector2(world_position.x, world_position.z)
    for zone in SURFACE_ZONES:
        var rect: Rect2 = zone["rect"]
        if rect.has_point(point):
            return _surface_data(
                str(zone["kind"]),
                str(zone["label"]).capitalize(),
                true,
                float(zone["grip_scale"]),
                float(zone["additional_drag"]),
                float(zone["traction_scale"]),
                float(zone["speed_scale"])
            )

    if _inside_arena(point):
        return _surface_data("grass", "Open runoff", true, 0.80, 3.5, 0.60, 0.55)
    return _surface_data("offroad", "Offroad", false, 1.0, 0.0, 1.0, 1.0)


func _surface_data(
    kind: String,
    label: String,
    on_track: bool,
    grip_scale: float,
    additional_drag: float,
    traction_scale: float,
    speed_scale: float
) -> Dictionary:
    return {
        "kind": kind,
        "label": label,
        "on_track": on_track,
        "grip_scale": grip_scale,
        "additional_drag": additional_drag,
        "traction_scale": traction_scale,
        "speed_scale": speed_scale,
    }


func _inside_arena(point: Vector2) -> bool:
    return absf(point.x) <= ARENA_HALF_SIZE.x and absf(point.y) <= ARENA_HALF_SIZE.y


func _build_arena() -> void:
    # The top is Y=0. The deep foundation meets the main ground at Y=-1,
    # while the box collision provides one continuous, seamless driving floor.
    _add_box_mesh(
        "HandlingLabFoundation",
        Vector3(ARENA_SIZE.x, 1.2, ARENA_SIZE.y),
        Vector3(0.0, -0.6, 0.0),
        _material(Color("657d52"), 1.0),
        true
    )


func _build_surface_zones() -> void:
    for zone in SURFACE_ZONES:
        var rect: Rect2 = zone["rect"]
        var center: Vector2 = rect.get_center()
        var surface_material: StandardMaterial3D = _material(zone["color"], 0.92)
        if str(zone["kind"]) == "ice":
            surface_material.roughness = 0.24
            surface_material.metallic = 0.12

        var plane: PlaneMesh = PlaneMesh.new()
        plane.size = rect.size
        var instance: MeshInstance3D = MeshInstance3D.new()
        instance.name = "Surface_" + str(zone["kind"])
        instance.mesh = plane
        instance.material_override = surface_material
        instance.position = Vector3(center.x, 0.025, center.y)
        instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(instance)

        _build_zone_border(rect)
        var label_position: Vector3 = Vector3(center.x, 1.8, rect.end.y - 30.0)
        _add_billboard_label(
            str(zone["label"]) + "\n" + str(zone["hint"]),
            label_position,
            36,
            0.025
        )


func _build_zone_border(rect: Rect2) -> void:
    var border_material: Material = _material(Color("f7f3df"), 0.85)
    var center: Vector2 = rect.get_center()
    var y: float = 0.055
    _add_box_mesh(
        "ZoneBorder", Vector3(rect.size.x, 0.035, 0.18),
        Vector3(center.x, y, rect.position.y), border_material
    )
    _add_box_mesh(
        "ZoneBorder", Vector3(rect.size.x, 0.035, 0.18),
        Vector3(center.x, y, rect.end.y), border_material
    )
    _add_box_mesh(
        "ZoneBorder", Vector3(0.18, 0.035, rect.size.y),
        Vector3(rect.position.x, y, center.y), border_material
    )
    _add_box_mesh(
        "ZoneBorder", Vector3(0.18, 0.035, rect.size.y),
        Vector3(rect.end.x, y, center.y), border_material
    )


func _build_perimeter() -> void:
    var wall_material: Material = _material(Color("33465a"), 0.88)
    var rail_material: Material = _material(Color("ffd95a"), 0.78)
    var wall_height: float = 2.2
    var thickness: float = 1.0
    var walls = [
        [Vector3(thickness, wall_height, ARENA_SIZE.y + 2.0), Vector3(-ARENA_HALF_SIZE.x - 0.5, wall_height * 0.5, 0.0)],
        [Vector3(thickness, wall_height, ARENA_SIZE.y + 2.0), Vector3(ARENA_HALF_SIZE.x + 0.5, wall_height * 0.5, 0.0)],
        [Vector3(ARENA_SIZE.x + 2.0, wall_height, thickness), Vector3(0.0, wall_height * 0.5, -ARENA_HALF_SIZE.y - 0.5)],
        [Vector3(ARENA_SIZE.x + 2.0, wall_height, thickness), Vector3(0.0, wall_height * 0.5, ARENA_HALF_SIZE.y + 0.5)],
    ]
    for wall in walls:
        _add_box_mesh("HandlingLabWall", wall[0], wall[1], wall_material, true)

    # Bright cap rails make the containment visible without filling the arena
    # with fences or obstructing the view of the surface exercises.
    _add_box_mesh("HandlingLabRail", Vector3(0.18, 0.18, ARENA_SIZE.y + 2.0), Vector3(-ARENA_HALF_SIZE.x - 0.5, 2.25, 0.0), rail_material)
    _add_box_mesh("HandlingLabRail", Vector3(0.18, 0.18, ARENA_SIZE.y + 2.0), Vector3(ARENA_HALF_SIZE.x + 0.5, 2.25, 0.0), rail_material)
    _add_box_mesh("HandlingLabRail", Vector3(ARENA_SIZE.x + 2.0, 0.18, 0.18), Vector3(0.0, 2.25, -ARENA_HALF_SIZE.y - 0.5), rail_material)
    _add_box_mesh("HandlingLabRail", Vector3(ARENA_SIZE.x + 2.0, 0.18, 0.18), Vector3(0.0, 2.25, ARENA_HALF_SIZE.y + 0.5), rail_material)

    var title: Label3D = Label3D.new()
    title.name = "HandlingLabTitle"
    title.text = "HANDLING LAB"
    title.font_size = 64
    title.pixel_size = 0.070
    title.modulate = Color("fff3b0")
    title.outline_modulate = Color("17202a")
    title.outline_size = 8
    title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    title.shaded = false
    title.position = Vector3(0.0, 3.4, -ARENA_HALF_SIZE.y + 1.0)
    add_child(title)


func _build_markings() -> void:
    var white: Material = _material(Color("f4f4f4"), 0.85)
    var black: Material = _material(Color("20242a"), 0.90)
    var yellow: Material = _material(Color("ffd95a"), 0.82)
    var columns: int = 12
    var tile_width: float = 48.0 / float(columns)
    for row in range(2):
        for column in range(columns):
            var x: float = (float(column) - float(columns - 1) * 0.5) * tile_width
            _add_box_mesh(
                "HandlingLabStartTile",
                Vector3(tile_width, 0.035, 0.8),
                Vector3(x, 0.075, 58.0 + float(row) * 0.8),
                white if (row + column) % 2 == 0 else black
            )

    for index in range(12):
        _add_box_mesh(
            "HandlingLabCenterDash",
            Vector3(0.18, 0.030, 3.0),
            Vector3(0.0, 0.065, -62.0 + float(index) * 9.0),
            yellow
        )
    _add_ground_label("ACCELERATION / BRAKING", Vector3(0.0, 0.09, 28.0), 40, 0.025)
    _add_ground_label("OPEN RUNOFF", Vector3(0.0, 0.09, -68.0), 36, 0.025)


func _add_billboard_label(text: String, world_position: Vector3, font_size: int, pixel_size: float) -> void:
    var label: Label3D = Label3D.new()
    label.text = text
    label.font_size = font_size
    label.pixel_size = pixel_size
    label.modulate = Color("ffffff")
    label.outline_modulate = Color("17202a")
    label.outline_size = 7
    label.shaded = false
    label.double_sided = true
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    label.position = world_position
    add_child(label)


func _add_ground_label(text: String, world_position: Vector3, font_size: int, pixel_size: float) -> void:
    var label: Label3D = Label3D.new()
    label.text = text
    label.font_size = font_size
    label.pixel_size = pixel_size
    label.modulate = Color("ffffff")
    label.outline_modulate = Color("17202a")
    label.outline_size = 6
    label.shaded = false
    label.double_sided = true
    label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
    label.position = world_position
    add_child(label)


func _material(color: Color, roughness: float) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
    material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    return material


func _add_box_mesh(
    mesh_name: String,
    size: Vector3,
    world_position: Vector3,
    material: Material,
    solid: bool = false
) -> MeshInstance3D:
    var box: BoxMesh = BoxMesh.new()
    box.size = size
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.name = mesh_name
    instance.mesh = box
    instance.material_override = material
    instance.position = world_position
    instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)

    if solid:
        var body: StaticBody3D = StaticBody3D.new()
        body.name = mesh_name + "Collision"
        body.position = world_position
        var collision: CollisionShape3D = CollisionShape3D.new()
        var shape: BoxShape3D = BoxShape3D.new()
        shape.size = size
        collision.shape = shape
        body.add_child(collision)
        add_child(body)
    return instance
