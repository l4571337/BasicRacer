extends Node3D

var track: RaceTrack
var car: RacerCar
var camera: Camera3D
var menu: TrackMenu
var best_times: BestTimes
var control_bindings: ControlBindings
var environment: Environment
var sunlight: DirectionalLight3D
var grass_material: StandardMaterial3D
var ground_visual: MeshInstance3D
var scenery: ComicScenery
var hud_layer: CanvasLayer
var lap_label: Label
var speed_label: Label
var track_label: Label
var surface_label: Label
var time_label: Label
var last_lap_label: Label
var best_lap_label: Label
var air_label: Label
var controls_label: Label
var lap: int = 1
var race_active: bool = false
var current_track_type: int = RaceTrack.TrackType.ALPINE
var current_car_style: int = CarCatalog.DEFAULT_STYLE
var race_time: float = 0.0
var last_lap_time: float = 0.0

var _checkpoints: Array[bool] = [false, false, false]
var _previous_progress: float = RaceTrack.START_PROGRESS
var _camera_look_target: Vector3 = Vector3.ZERO
var _skip_camera_update: bool = false
var _handling_steering_overrides: Dictionary = {}
var _handling_grip_overrides: Dictionary = {}


func _ready() -> void:
    get_viewport().msaa_3d = Viewport.MSAA_4X
    if control_bindings == null:
        control_bindings = ControlBindings.new()
        control_bindings.load_from_disk()
    _setup_input()
    best_times = BestTimes.new()
    _build_environment()

    track = _create_track(current_track_type)
    add_child(track)
    _apply_track_style(current_track_type)

    car = RacerCar.new()
    car.car_style = current_car_style
    car.track = track
    add_child(car)

    _build_camera()
    _build_hud()

    menu = TrackMenu.new()
    menu.best_times = best_times
    menu.control_bindings = control_bindings
    menu.selected_car_style = current_car_style
    menu.track_selected.connect(start_race)
    menu.car_selected.connect(_on_car_selected)
    menu.controls_changed.connect(_on_controls_changed)
    menu.handling_steering_changed.connect(_on_handling_steering_changed)
    menu.handling_grip_changed.connect(_on_handling_grip_changed)
    menu.handling_steering_reset.connect(_on_handling_steering_reset)
    menu.resume_requested.connect(resume_handling_test)
    add_child(menu)

    restart_race()
    show_mode_menu()


func _process(delta: float) -> void:
    if not race_active:
        return

    var handling_lab: bool = track != null and track.is_handling_lab()
    if not handling_lab:
        race_time += delta
    if _skip_camera_update:
        _skip_camera_update = false
    else:
        _update_camera(delta)
    if handling_lab:
        _update_hud()
    else:
        update_race_progress()


func _unhandled_input(event: InputEvent) -> void:
    if not race_active:
        return

    if event.is_action_pressed(&"menu"):
        show_track_menu()
        get_viewport().set_input_as_handled()
    elif event.is_action_pressed(&"reset"):
        restart_race()
        get_viewport().set_input_as_handled()


func _on_controls_changed() -> void:
    _setup_input()
    _update_controls_hint()


func _on_car_selected(car_style: int) -> void:
    current_car_style = car_style
    car.set_car_style(car_style)
    _apply_current_steering()
    _update_hud()


func _on_handling_steering_changed(angle_degrees: float) -> void:
    if current_track_type != RaceTrack.TrackType.HANDLING:
        return
    var clamped_angle: float = clampf(
        angle_degrees, RacerCar.TEST_STEERING_MIN_DEG, RacerCar.TEST_STEERING_MAX_DEG
    )
    _handling_steering_overrides[current_car_style] = clamped_angle
    car.set_handling_steering_degrees(clamped_angle)
    _update_hud()


func _on_handling_grip_changed(front_percent: float, rear_percent: float) -> void:
    if current_track_type != RaceTrack.TrackType.HANDLING:
        return
    var front: float = clampf(front_percent, RacerCar.TEST_GRIP_MIN_PERCENT, RacerCar.TEST_GRIP_MAX_PERCENT)
    var rear: float = clampf(rear_percent, RacerCar.TEST_GRIP_MIN_PERCENT, RacerCar.TEST_GRIP_MAX_PERCENT)
    _handling_grip_overrides[current_car_style] = Vector2(front, rear)
    car.set_handling_grip_percent(front, rear)
    _update_hud()


func _on_handling_steering_reset() -> void:
    if current_track_type != RaceTrack.TrackType.HANDLING:
        return
    _handling_steering_overrides.erase(current_car_style)
    _handling_grip_overrides.erase(current_car_style)
    car.reset_handling_steering()
    car.reset_handling_grip()
    _sync_handling_steering_menu()
    _update_hud()


func start_race(track_type: int) -> void:
    car.set_physics_process(false)
    _release_driving_inputs()
    current_track_type = track_type
    last_lap_time = 0.0

    if track == null or track.track_type != track_type:
        _replace_track(track_type)
    if car.car_style != current_car_style:
        car.set_car_style(current_car_style)
    _apply_current_steering()

    restart_race()
    race_active = true
    hud_layer.visible = true
    menu.close_menu()
    car.set_physics_process(true)


func show_mode_menu() -> void:
    race_active = false
    car.set_physics_process(false)
    car.reset_to(car.global_transform)
    _release_driving_inputs()
    hud_layer.visible = false
    menu.open_mode_menu()


func show_track_menu() -> void:
    var handling_lab: bool = (
        current_track_type == RaceTrack.TrackType.HANDLING
        and track != null
        and track.is_handling_lab()
    )
    race_active = false
    car.set_physics_process(false)
    if not handling_lab:
        car.reset_to(car.global_transform)
    # The live lab menu freezes the current dynamic state for Resume. Other
    # tracks retain their original stopped-car menu behavior.
    _release_driving_inputs()
    hud_layer.visible = false
    _sync_handling_steering_menu()
    menu.open_menu()


func resume_handling_test() -> void:
    if current_track_type != RaceTrack.TrackType.HANDLING or track == null or not track.is_handling_lab():
        return
    _apply_current_steering()
    _release_driving_inputs()
    race_active = true
    hud_layer.visible = true
    menu.close_menu()
    car.set_physics_process(true)
    _update_hud()


func _apply_current_steering() -> void:
    var handling_lab: bool = (
        current_track_type == RaceTrack.TrackType.HANDLING
        and track != null
        and track.is_handling_lab()
    )
    car.set_handling_test_active(handling_lab)
    if handling_lab:
        car.set_handling_steering_degrees(_current_handling_steering_degrees())
        var grip: Vector2 = _current_handling_grip()
        car.set_handling_grip_percent(grip.x, grip.y)
    _sync_handling_steering_menu()


func _current_handling_steering_degrees() -> float:
    if _handling_steering_overrides.has(current_car_style):
        return float(_handling_steering_overrides[current_car_style])
    return car.get_standard_steering_degrees()


func _current_handling_grip() -> Vector2:
    return _handling_grip_overrides.get(current_car_style, Vector2(100.0, 100.0))


func _sync_handling_steering_menu() -> void:
    if menu == null or car == null:
        return
    var handling_lab: bool = (
        current_track_type == RaceTrack.TrackType.HANDLING
        and track != null
        and track.is_handling_lab()
    )
    var grip: Vector2 = _current_handling_grip()
    menu.set_handling_steering_context(
        handling_lab,
        _current_handling_steering_degrees(),
        car.get_standard_steering_degrees(),
        grip.x,
        grip.y
    )


func _replace_track(track_type: int) -> void:
    var old_track: RaceTrack = track
    remove_child(old_track)
    old_track.queue_free()

    track = _create_track(track_type)
    add_child(track)
    car.track = track
    _apply_track_style(track_type)


func _create_track(track_type: int) -> RaceTrack:
    var new_track: RaceTrack
    if track_type == RaceTrack.TrackType.HANDLING:
        new_track = HandlingLabTrack.new()
    else:
        new_track = RaceTrack.new()
    new_track.track_type = track_type
    return new_track


func restart_race() -> void:
    lap = 1
    race_time = 0.0
    _checkpoints = [false, false, false]
    _previous_progress = RaceTrack.START_PROGRESS
    car.reset_to(track.get_start_transform())
    _snap_camera()
    _skip_camera_update = true
    _update_hud()


func update_race_progress() -> void:
    if not race_active or track == null or car == null or track.is_handling_lab():
        return

    var info: Dictionary = track.get_track_info(car.global_position)
    var progress: float = float(info.progress)

    if progress >= 0.20 and progress <= 0.30:
        _checkpoints[0] = true
    if progress >= 0.45 and progress <= 0.55:
        _checkpoints[1] = true
    if progress >= 0.70 and progress <= 0.80:
        _checkpoints[2] = true

    var crossed_finish: bool = _previous_progress > 0.85 and progress < 0.15
    if crossed_finish and _has_all_checkpoints():
        last_lap_time = race_time
        best_times.record_lap(current_track_type, last_lap_time)
        race_time = 0.0
        lap += 1
        _checkpoints = [false, false, false]

    _previous_progress = progress
    _update_hud()


func _has_all_checkpoints() -> bool:
    return _checkpoints[0] and _checkpoints[1] and _checkpoints[2]


func _build_environment() -> void:
    environment = Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("8bd3ff")
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("ffffff")
    environment.ambient_light_energy = 0.5

    var world_environment: WorldEnvironment = WorldEnvironment.new()
    world_environment.environment = environment
    add_child(world_environment)

    sunlight = DirectionalLight3D.new()
    sunlight.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
    sunlight.light_color = Color("ffffff")
    sunlight.light_energy = 0.85
    sunlight.shadow_enabled = true
    add_child(sunlight)

    grass_material = StandardMaterial3D.new()
    grass_material.albedo_color = Color("3f7f3f")
    grass_material.roughness = 1.0
    grass_material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
    grass_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

    ground_visual = MeshInstance3D.new()
    ground_visual.name = "GroundVisual"
    var plane: PlaneMesh = PlaneMesh.new()
    plane.size = Vector2(4000.0, 4000.0)
    ground_visual.mesh = plane
    ground_visual.material_override = grass_material
    ground_visual.position.y = RaceTrack.GROUND_Y
    ground_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(ground_visual)

    var ground_body: StaticBody3D = StaticBody3D.new()
    var ground_collision: CollisionShape3D = CollisionShape3D.new()
    var ground_shape: BoxShape3D = BoxShape3D.new()
    ground_shape.size = Vector3(4000.0, 0.2, 4000.0)
    ground_collision.shape = ground_shape
    ground_collision.position.y = RaceTrack.GROUND_Y - 0.1
    ground_body.add_child(ground_collision)
    add_child(ground_body)

    scenery = ComicScenery.new()
    scenery.track_type = current_track_type
    add_child(scenery)
    _apply_track_style(current_track_type)


func _apply_track_style(track_type: int) -> void:
    var sky_color: Color = Color("8bd3ff")
    var ground_color: Color = Color("3f7f3f")
    var ambient_color: Color = Color("ffffff")
    var sun_color: Color = Color("ffffff")
    var sun_energy: float = 0.85
    match track_type:
        RaceTrack.TrackType.CANYON:
            sky_color = Color("f2b88a")
            ground_color = Color("a86f45")
            ambient_color = Color("ffe3c2")
            sun_color = Color("fff1d6")
            sun_energy = 0.9
        RaceTrack.TrackType.RALLY:
            sky_color = Color("9fc8d8")
            ground_color = Color("405f3a")
            ambient_color = Color("dde8dd")
            sun_color = Color("fff4e0")
            sun_energy = 0.8
        RaceTrack.TrackType.HANDLING:
            sky_color = Color("9fc8e8")
            ground_color = Color("657d52")
            ambient_color = Color("e8f2ff")
            sun_color = Color("fff4e0")
            sun_energy = 0.85

    environment.background_color = sky_color
    environment.ambient_light_color = ambient_color
    grass_material.albedo_color = ground_color
    if ground_visual != null:
        # Race tracks supply a joined rolling/outer ground. Keeping the old
        # coplanar global plane here caused far-field z-fighting.
        ground_visual.visible = track_type == RaceTrack.TrackType.HANDLING
    sunlight.light_color = sun_color
    sunlight.light_energy = sun_energy
    scenery.set_track(track)


func _build_camera() -> void:
    camera = Camera3D.new()
    camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    camera.fov = 68.0
    camera.near = 0.1
    camera.far = 1200.0
    add_child(camera)
    camera.current = true


func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    add_child(hud_layer)

    lap_label = Label.new()
    lap_label.name = "LapLabel"
    lap_label.position = Vector2(24.0, 18.0)
    _style_label(lap_label, 30)
    hud_layer.add_child(lap_label)

    speed_label = Label.new()
    speed_label.name = "SpeedLabel"
    speed_label.position = Vector2(24.0, 60.0)
    _style_label(speed_label, 24)
    hud_layer.add_child(speed_label)

    track_label = Label.new()
    track_label.name = "TrackLabel"
    track_label.position = Vector2(24.0, 100.0)
    _style_label(track_label, 18)
    hud_layer.add_child(track_label)

    surface_label = Label.new()
    surface_label.name = "SurfaceLabel"
    surface_label.position = Vector2(24.0, 130.0)
    _style_label(surface_label, 20)
    surface_label.add_theme_color_override("font_color", Color("fff3b0"))
    hud_layer.add_child(surface_label)

    time_label = Label.new()
    time_label.name = "TimeLabel"
    _style_label(time_label, 28)
    hud_layer.add_child(time_label)
    _set_right_label_layout(time_label, 18.0, 58.0)

    last_lap_label = Label.new()
    last_lap_label.name = "LastLapLabel"
    _style_label(last_lap_label, 18)
    hud_layer.add_child(last_lap_label)
    _set_right_label_layout(last_lap_label, 64.0, 88.0)

    best_lap_label = Label.new()
    best_lap_label.name = "BestLapLabel"
    _style_label(best_lap_label, 18)
    hud_layer.add_child(best_lap_label)
    _set_right_label_layout(best_lap_label, 90.0, 114.0)

    air_label = Label.new()
    air_label.name = "AirLabel"
    air_label.text = "AIR!"
    _style_label(air_label, 30)
    air_label.add_theme_color_override("font_color", Color("fff3b0"))
    hud_layer.add_child(air_label)
    air_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
    air_label.offset_left = -120.0
    air_label.offset_top = 18.0
    air_label.offset_right = 120.0
    air_label.offset_bottom = 58.0
    air_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    air_label.visible = false

    controls_label = Label.new()
    controls_label.name = "ControlsHint"
    _style_label(controls_label, 18)
    hud_layer.add_child(controls_label)
    controls_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    controls_label.offset_left = 24.0
    controls_label.offset_top = -48.0
    controls_label.offset_right = -24.0
    controls_label.offset_bottom = -18.0
    controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _update_controls_hint()


func _update_controls_hint() -> void:
    if controls_label == null or control_bindings == null:
        return
    var accelerate_primary: String = control_bindings.get_key_name(control_bindings.get_key("accelerate", 0))
    var accelerate_alternative: String = control_bindings.get_key_name(control_bindings.get_key("accelerate", 1))
    var brake_primary: String = control_bindings.get_key_name(control_bindings.get_key("brake", 0))
    var brake_alternative: String = control_bindings.get_key_name(control_bindings.get_key("brake", 2))
    var left_key: String = control_bindings.get_key_name(control_bindings.get_key("steer_left", 0))
    var right_key: String = control_bindings.get_key_name(control_bindings.get_key("steer_right", 0))
    var reset_key: String = control_bindings.get_key_name(control_bindings.get_key("reset", 0))
    controls_label.text = "%s/%s: Accelerate   |   %s/%s: Brake   |   %s/%s: Steer   |   %s: Restart   |   Esc: Menu" % [
        accelerate_primary,
        accelerate_alternative,
        brake_primary,
        brake_alternative,
        left_key,
        right_key,
        reset_key,
    ]


func _set_right_label_layout(label: Label, top: float, bottom: float) -> void:
    label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    label.offset_left = -360.0
    label.offset_top = top
    label.offset_right = -24.0
    label.offset_bottom = bottom
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _style_label(label: Label, font_size: int) -> void:
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color.WHITE)
    label.add_theme_color_override("font_outline_color", Color("17202a"))
    label.add_theme_constant_override("outline_size", 5)


func _snap_camera() -> void:
    var car_transform: Transform3D = car.global_transform
    var forward: Vector3 = -car_transform.basis.z
    camera.global_position = car_transform.origin - forward * 8.0 + Vector3.UP * 4.2
    _camera_look_target = car_transform.origin + forward * 4.0 + Vector3.UP * 0.8
    camera.look_at(_camera_look_target, Vector3.UP)
    camera.reset_physics_interpolation()


func _update_camera(delta: float) -> void:
    var car_transform: Transform3D = car.get_global_transform_interpolated()
    var forward: Vector3 = -car_transform.basis.z
    var desired_position: Vector3 = car_transform.origin - forward * 8.0 + Vector3.UP * 4.2
    var desired_target: Vector3 = car_transform.origin + forward * 4.0 + Vector3.UP * 0.8
    var weight: float = 1.0 - exp(-6.0 * delta)
    camera.global_position = camera.global_position.lerp(desired_position, weight)
    _camera_look_target = _camera_look_target.lerp(desired_target, weight)
    camera.look_at(_camera_look_target, Vector3.UP)


func _update_hud() -> void:
    var handling_lab: bool = track != null and track.is_handling_lab()
    if lap_label != null:
        lap_label.text = "Free roam" if handling_lab else "Lap %d" % lap
    if speed_label != null and car != null:
        speed_label.text = "%d km/h" % roundi(car.get_speed_kmh())
    if track_label != null:
        track_label.text = "%s  |  %s" % [
            RaceTrack.get_track_name(current_track_type),
            CarCatalog.get_car_name(current_car_style),
        ]
    if surface_label != null:
        surface_label.visible = handling_lab and car != null
        if handling_lab and car != null:
            surface_label.text = "Surface: %s  |  Steering: %.1f° (default %.1f°)\nGrip front/rear: %.0f%% / %.0f%% (default 100%% / 100%%)" % [
                car.get_surface_name(),
                car.get_handling_steering_degrees(),
                car.get_standard_steering_degrees(),
                car.get_front_grip_percent(),
                car.get_rear_grip_percent(),
            ]
    if time_label != null:
        time_label.text = "No lap timer" if handling_lab else "Time " + BestTimes.format_time(race_time)
    if last_lap_label != null:
        last_lap_label.text = "" if handling_lab else "Last " + _optional_time(last_lap_time)
    if best_lap_label != null and best_times != null:
        best_lap_label.text = "" if handling_lab else "Best " + _optional_time(best_times.get_best_time(current_track_type))
    if air_label != null and car != null:
        var airborne: bool = car.is_airborne() and car.get_air_time() > 0.05
        air_label.visible = airborne


func _optional_time(seconds: float) -> String:
    if seconds <= 0.0:
        return "--:--.---"
    return BestTimes.format_time(seconds)


func _setup_input() -> void:
    for action in ControlBindings.ACTIONS:
        _bind_keys(StringName(action), control_bindings.get_keys(action))


func _bind_keys(action: StringName, keys: Array) -> void:
    if InputMap.has_action(action):
        InputMap.action_erase_events(action)
    else:
        InputMap.add_action(action)
    for key in keys:
        var event: InputEventKey = InputEventKey.new()
        event.physical_keycode = key
        InputMap.action_add_event(action, event)


func _release_driving_inputs() -> void:
    for action in [&"accelerate", &"brake", &"steer_left", &"steer_right"]:
        Input.action_release(action)
