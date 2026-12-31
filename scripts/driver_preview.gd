class_name DriverPreview
extends PanelContainer

const WAITRESS_MODEL: PackedScene = preload("res://assets/models/driver_female_menu.glb")
const ROTATION_FREQUENCY: float = 0.65
const ROTATION_RANGE: float = 0.45
const ROTATION_CENTER: float = -0.20

var _viewport: SubViewport
var _turntable: Node3D
var _rotation_time: float = 0.0
var _active: bool = false


func _ready() -> void:
    custom_minimum_size = Vector2(360.0, 520.0)
    mouse_filter = Control.MOUSE_FILTER_IGNORE

    var style: StyleBoxFlat = StyleBoxFlat.new()
    style.bg_color = Color("102b3a")
    style.border_color = Color("5f7d92")
    style.set_border_width_all(2)
    style.set_corner_radius_all(12)
    style.set_content_margin_all(4.0)
    add_theme_stylebox_override("panel", style)

    var surface: SubViewportContainer = SubViewportContainer.new()
    surface.name = "PreviewSurface"
    surface.custom_minimum_size = Vector2(356.0, 516.0)
    surface.stretch = true
    surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(surface)

    _viewport = SubViewport.new()
    _viewport.name = "WaitressViewport"
    _viewport.own_world_3d = true
    _viewport.transparent_bg = true
    _viewport.msaa_3d = Viewport.MSAA_4X
    _viewport.gui_disable_input = true
    _viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
    surface.add_child(_viewport)

    var world_environment: WorldEnvironment = WorldEnvironment.new()
    var environment: Environment = Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.02, 0.05, 0.08, 0.0)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("e8e1ff")
    environment.ambient_light_energy = 0.40
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world_environment.environment = environment
    _viewport.add_child(world_environment)

    var key_light: DirectionalLight3D = _add_directional_light(Vector3(-35.0, -30.0, 0.0), Color("fff1df"), 0.85)
    key_light.shadow_enabled = true
    _add_directional_light(Vector3(-20.0, 140.0, 0.0), Color("c9d8ff"), 0.40)

    _turntable = Node3D.new()
    _turntable.name = "WaitressTurntable"
    _viewport.add_child(_turntable)

    var model: Node3D = WAITRESS_MODEL.instantiate() as Node3D
    model.name = "WaitressModel"
    _turntable.add_child(model)
    _configure_materials(model)

    var bounds: AABB = _model_bounds(model)
    var center: Vector3 = bounds.position + bounds.size * 0.5
    _turntable.position = center
    model.position = -center
    _turntable.rotation.y = ROTATION_CENTER

    _add_pedestal(center, bounds.position.y)
    _add_camera(center, bounds.size)


func _process(delta: float) -> void:
    if _viewport == null:
        return
    var active: bool = _active and is_visible_in_tree()
    _viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
    if active:
        _rotation_time += delta
        _turntable.rotation.y = ROTATION_CENTER + sin(_rotation_time * ROTATION_FREQUENCY) * ROTATION_RANGE


func set_preview_active(active: bool) -> void:
    _active = active
    if _viewport != null:
        var running: bool = _active and is_visible_in_tree()
        _viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if running else SubViewport.UPDATE_DISABLED


func get_preview_viewport() -> SubViewport:
    return _viewport


func get_turntable() -> Node3D:
    return _turntable


func _add_directional_light(rotation: Vector3, color: Color, energy: float) -> DirectionalLight3D:
    var light: DirectionalLight3D = DirectionalLight3D.new()
    light.rotation_degrees = rotation
    light.light_color = color
    light.light_energy = energy
    light.shadow_enabled = false
    _viewport.add_child(light)
    return light


func _configure_materials(model: Node3D) -> void:
    for node in model.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance: MeshInstance3D = node as MeshInstance3D
        if mesh_instance == null or mesh_instance.mesh == null:
            continue
        mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        # Duplicate resources so preview-only shading can never leak into gameplay.
        mesh_instance.mesh = mesh_instance.mesh.duplicate() as Mesh
        for surface_index in range(mesh_instance.mesh.get_surface_count()):
            var material: StandardMaterial3D = mesh_instance.mesh.surface_get_material(surface_index) as StandardMaterial3D
            if material != null:
                var preview_material: StandardMaterial3D = material.duplicate() as StandardMaterial3D
                # Preserve the source's unlit eyes/hair, but give the subdivided
                # skin and fitted outfit their imported PBR/normal-map shading.
                if preview_material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
                    preview_material.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
                mesh_instance.mesh.surface_set_material(surface_index, preview_material)


func _model_bounds(model: Node3D) -> AABB:
    var bounds: AABB = AABB()
    var first: bool = true
    for node in model.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance: MeshInstance3D = node as MeshInstance3D
        if mesh_instance == null or mesh_instance.mesh == null:
            continue
        var relative: Transform3D = mesh_instance.transform
        var parent: Node = mesh_instance.get_parent()
        while parent != null and parent != model:
            relative = (parent as Node3D).transform * relative
            parent = parent.get_parent()
        var local: AABB = relative * mesh_instance.mesh.get_aabb()
        if first:
            bounds = local
            first = false
        else:
            bounds = bounds.merge(local)
    return bounds


func _add_pedestal(center: Vector3, bottom: float) -> void:
    var base_material: StandardMaterial3D = StandardMaterial3D.new()
    base_material.albedo_color = Color("315a73")
    base_material.roughness = 0.82
    base_material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON

    var base: MeshInstance3D = MeshInstance3D.new()
    var cylinder: CylinderMesh = CylinderMesh.new()
    cylinder.top_radius = 0.43
    cylinder.bottom_radius = 0.46
    cylinder.height = 0.04
    cylinder.radial_segments = 48
    cylinder.rings = 1
    base.mesh = cylinder
    base.material_override = base_material
    base.position = Vector3(center.x, bottom - 0.02, center.z)
    base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _viewport.add_child(base)

    var ring_material: StandardMaterial3D = StandardMaterial3D.new()
    ring_material.albedo_color = Color("f2c14e")
    ring_material.emission_enabled = true
    ring_material.emission = Color("8a6420")
    ring_material.emission_energy_multiplier = 0.35

    var ring: MeshInstance3D = MeshInstance3D.new()
    var torus: TorusMesh = TorusMesh.new()
    torus.inner_radius = 0.41
    torus.outer_radius = 0.44
    torus.rings = 48
    torus.ring_segments = 8
    ring.mesh = torus
    ring.material_override = ring_material
    ring.position = Vector3(center.x, bottom + 0.003, center.z)
    ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _viewport.add_child(ring)


func _add_camera(center: Vector3, model_size: Vector3) -> void:
    var camera: Camera3D = Camera3D.new()
    camera.name = "PreviewCamera"
    camera.fov = 32.0
    camera.near = 0.05
    camera.far = 10.0
    _viewport.add_child(camera)
    # Fit the complete standing figure with a small margin instead of reusing
    # the seated driver's much closer camera.
    var distance: float = model_size.y * 0.62 / tan(deg_to_rad(camera.fov * 0.5))
    camera.position = center + Vector3(0.0, 0.08, -distance)
    camera.look_at(center + Vector3(0.0, -0.03, 0.0), Vector3.UP)
    camera.current = true
