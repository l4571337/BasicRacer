class_name DriverPreview
extends PanelContainer

const WAITRESS_MODEL: PackedScene = preload("res://assets/models/driver_female_menu.glb")
const STORY_WAITRESS_MODEL: PackedScene = preload("res://assets/models/driver_female_story.glb")
const STORY_CLIP: StringName = &"Invitation_Idle"
const ROTATION_FREQUENCY: float = 0.65
const ROTATION_RANGE: float = 0.45
const ROTATION_CENTER: float = -0.20

# Racing keeps the original static model, pedestal, and turntable. Story Mode
# opts into the separate skinned export before entering the scene tree.
var model_scene: PackedScene = WAITRESS_MODEL
var story_animation_enabled: bool = false
var pedestal_enabled: bool = true

var _viewport: SubViewport
var _turntable: Node3D
var _pedestal: Node3D
var _rotation_time: float = 0.0
var _turntable_blend: float = 1.0
var _turntable_blend_from: float = 0.0
var _active: bool = false
var _story_scene: String = "garage"
var _animation_player: AnimationPlayer
var _skeleton: Skeleton3D
var _motion_bounds: AABB
var _animation_name: StringName = &""
var _animation_playing: bool = false
var _animation_resume_position: float = 0.0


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

    var model: Node3D = Node3D.new()
    model.name = "WaitressModel"
    _turntable.add_child(model)
    var model_instance: Node3D = model_scene.instantiate() as Node3D
    model.add_child(model_instance)
    _configure_materials(model_instance)
    _setup_story_animation(model_instance)

    # Bind-mesh AABBs include the source T-pose. Story framing instead uses
    # vertices posed by the actual skeleton at rest and maximum reach.
    var bounds: AABB = _story_motion_bounds(model_instance) if story_animation_enabled else _model_bounds(model_instance)
    _motion_bounds = bounds
    var center: Vector3 = bounds.position + bounds.size * 0.5
    _turntable.position = center
    model.position = -center
    _turntable.rotation.y = 0.0 if story_animation_enabled else ROTATION_CENTER

    _add_pedestal(center, bounds.position.y)
    _add_camera(center, bounds.size)


func _process(delta: float) -> void:
    if _viewport == null:
        return
    var active: bool = _active and is_visible_in_tree()
    _viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
    _sync_animation(active)
    if active:
        var target_angle: float = 0.0
        if not story_animation_enabled or _story_scene != "garage":
            _rotation_time += delta
            target_angle = ROTATION_CENTER + sin(_rotation_time * ROTATION_FREQUENCY) * ROTATION_RANGE
        if story_animation_enabled:
            _turntable_blend = minf(1.0, _turntable_blend + delta * 3.0)
            var weight: float = smoothstep(0.0, 1.0, _turntable_blend)
            _turntable.rotation.y = lerpf(_turntable_blend_from, target_angle, weight)
        else:
            # Preserve the racing preview's original turntable exactly.
            _turntable.rotation.y = target_angle


func set_preview_active(active: bool) -> void:
    _active = active
    if _viewport != null:
        var running: bool = _active and is_visible_in_tree()
        _viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if running else SubViewport.UPDATE_DISABLED
        _sync_animation(running)


func set_story_scene(value: String) -> void:
    if not story_animation_enabled or _story_scene == value:
        return
    _story_scene = value
    if _turntable != null:
        _turntable_blend_from = _turntable.rotation.y
        _turntable_blend = 0.0
        if value != "garage":
            _rebase_turntable_phase(_turntable_blend_from)
    if _animation_player == null:
        return
    _animation_playing = false
    _animation_player.pause()
    if value != "garage":
        # Non-garage scenes and rewards retain the approved standing pose.
        _animation_resume_position = 0.0
        _animation_player.seek(0.0, true)
    _sync_animation(_active and is_visible_in_tree())


func _rebase_turntable_phase(angle: float) -> void:
    var normalized: float = clampf((angle - ROTATION_CENTER) / ROTATION_RANGE, -1.0, 1.0)
    _rotation_time = asin(normalized) / ROTATION_FREQUENCY


func restart_story_animation() -> void:
    if _animation_player == null or _animation_name == &"":
        return
    _animation_playing = false
    _animation_resume_position = 0.0
    _animation_player.pause()
    _animation_player.seek(0.0, true)
    _sync_animation(_active and is_visible_in_tree())


func _sync_animation(active: bool) -> void:
    if _animation_player == null or _animation_name == &"":
        return
    var should_play: bool = active and story_animation_enabled and _story_scene == "garage"
    if should_play and not _animation_playing:
        _animation_player.play(_animation_name)
        _animation_player.seek(_animation_resume_position, true)
        _animation_playing = true
    elif not should_play and _animation_playing:
        _animation_resume_position = _animation_player.current_animation_position
        _animation_player.pause()
        _animation_playing = false


func get_preview_viewport() -> SubViewport:
    return _viewport


func get_turntable() -> Node3D:
    return _turntable


func get_animation_player() -> AnimationPlayer:
    return _animation_player


func get_skeleton() -> Skeleton3D:
    return _skeleton


func get_pedestal() -> Node3D:
    return _pedestal


func get_story_scene() -> String:
    return _story_scene


func get_motion_bounds() -> AABB:
    return _motion_bounds


func _setup_story_animation(model: Node3D) -> void:
    if not story_animation_enabled:
        return
    _animation_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
    _skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
    if _animation_player == null or _skeleton == null:
        push_error("Story waitress is missing its AnimationPlayer or Skeleton3D")
        return
    for candidate in _animation_player.get_animation_list():
        if str(candidate) == str(STORY_CLIP) or str(candidate).ends_with(str(STORY_CLIP)):
            _animation_name = StringName(str(candidate))
            break
    if _animation_name == &"":
        push_error("Story waitress clip is missing: " + str(STORY_CLIP))
        return
    var clip: Animation = _animation_player.get_animation(_animation_name)
    clip.loop_mode = Animation.LOOP_LINEAR
    _animation_player.play(_animation_name)
    _animation_player.seek(0.0, true)
    _animation_player.pause()
    _animation_resume_position = 0.0
    _animation_playing = false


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


func _story_motion_bounds(model: Node3D) -> AABB:
    if _animation_player == null or _skeleton == null:
        return _model_bounds(model).grow(0.06)
    var resume_position: float = _animation_resume_position
    _animation_player.pause()
    var combined: AABB = AABB()
    var first: bool = true
    for time in [0.0, 3.0]:
        _animation_player.seek(time, true)
        var sample: AABB = _posed_model_bounds(model, _skeleton)
        if first:
            combined = sample
            first = false
        else:
            combined = combined.merge(sample)
    _animation_player.seek(resume_position, true)
    _animation_resume_position = resume_position
    if first:
        return _model_bounds(model).grow(0.06)
    # Covers small intermediate breathing/reach frames between the two samples.
    return combined.grow(0.06)


func _posed_model_bounds(model: Node3D, skeleton: Skeleton3D) -> AABB:
    var result: AABB = AABB()
    var first: bool = true
    var model_inverse: Transform3D = model.global_transform.affine_inverse()
    for node in model.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance: MeshInstance3D = node as MeshInstance3D
        var skin: Skin = mesh_instance.skin
        if skin == null or mesh_instance.mesh == null:
            continue
        var bind_transforms: Array[Transform3D] = []
        for bind in range(skin.get_bind_count()):
            var bone: int = skeleton.find_bone(skin.get_bind_name(bind))
            if bone < 0:
                push_error("Story skin bind has no skeleton bone: " + skin.get_bind_name(bind))
                bind_transforms.append(Transform3D.IDENTITY)
            else:
                bind_transforms.append(skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind))
        for surface_index in range(mesh_instance.mesh.get_surface_count()):
            var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
            var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
            var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
            if vertices.is_empty() or bones.size() != weights.size() or bones.size() % vertices.size() != 0:
                push_error("Story skin has inconsistent vertex/joint arrays")
                continue
            var stride: int = bones.size() / vertices.size()
            for index in range(vertices.size()):
                var point: Vector3 = Vector3.ZERO
                var weighted: bool = false
                for joint in range(stride):
                    var offset: int = index * stride + joint
                    var weight: float = weights[offset]
                    var bind: int = bones[offset]
                    if weight > 0.0 and bind >= 0 and bind < bind_transforms.size():
                        point += (bind_transforms[bind] * vertices[index]) * weight
                        weighted = true
                if not weighted:
                    continue
                var local: Vector3 = model_inverse * (skeleton.global_transform * point)
                if first:
                    result = AABB(local, Vector3.ZERO)
                    first = false
                else:
                    result = result.expand(local)
    return result


func _add_pedestal(center: Vector3, bottom: float) -> void:
    _pedestal = Node3D.new()
    _pedestal.name = "PreviewPedestal"
    _pedestal.visible = pedestal_enabled
    _viewport.add_child(_pedestal)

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
    _pedestal.add_child(base)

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
    _pedestal.add_child(ring)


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
