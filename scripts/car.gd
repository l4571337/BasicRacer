class_name RacerCar
extends CharacterBody3D

enum CarStyle { RACE, RALLY }

const STEERING_RESPONSE: float = 6.0
const STEERING_CENTER_RESPONSE: float = 8.0
const DRIFT_TURN_MULTIPLIER: float = 1.45
const DRIFT_MIN_SPEED: float = 4.0
const GRAVITY: float = 18.0

var track: RaceTrack
var car_style: int = CarStyle.RACE
var speed: float = 0.0
var max_speed: float = 24.0
var max_reverse_speed: float = 8.0
var offroad_max_speed: float = 8.0
var acceleration: float = 13.5
var reverse_acceleration: float = 9.0
var braking: float = 24.0
var friction: float = 7.0
var offroad_drag: float = 12.0
var turn_rate: float = 1.8
var normal_grip: float = 15.0
var loose_grip: float = 15.0
var drift_grip: float = 1.6
var offroad_grip: float = 5.5
var handbrake_drag: float = 2.5
var rolling_resistance: float = 0.0

var _steering: float = 0.0
var _is_drifting: bool = false
var _visuals: Node3D
var _collision: CollisionShape3D
var _collision_shape: CapsuleShape3D


func _ready() -> void:
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    floor_snap_length = 0.6
    floor_max_angle = deg_to_rad(50.0)
    _build_collision()
    set_car_style(car_style)


func set_car_style(style: int) -> void:
    if style == car_style and _visuals != null:
        return
    car_style = style
    _configure_handling()

    if _visuals != null:
        remove_child(_visuals)
        _visuals.queue_free()
    _visuals = Node3D.new()
    _visuals.name = "CarVisuals"
    add_child(_visuals)

    if car_style == CarStyle.RALLY:
        _build_rally_car()
    else:
        _build_race_car()
    _update_collision_shape()
    reset_physics_interpolation()


func _configure_handling() -> void:
    if car_style == CarStyle.RALLY:
        max_speed = 20.0
        max_reverse_speed = 8.0
        offroad_max_speed = 14.0
        acceleration = 11.5
        reverse_acceleration = 9.0
        braking = 22.0
        friction = 6.0
        offroad_drag = 7.0
        turn_rate = 1.9
        normal_grip = 11.0
        loose_grip = 8.5
        drift_grip = 1.3
        offroad_grip = 9.0
        handbrake_drag = 2.0
        rolling_resistance = 1.2
    else:
        max_speed = 24.0
        max_reverse_speed = 8.0
        offroad_max_speed = 8.0
        acceleration = 13.5
        reverse_acceleration = 9.0
        braking = 24.0
        friction = 7.0
        offroad_drag = 12.0
        turn_rate = 1.8
        normal_grip = 15.0
        loose_grip = 15.0
        drift_grip = 1.6
        offroad_grip = 5.5
        handbrake_drag = 2.5
        rolling_resistance = 0.0


func _physics_process(delta: float) -> void:
    var on_track: bool = true
    var surface_normal: Vector3 = Vector3.UP
    if track != null:
        var info: Dictionary = track.get_track_info(global_position)
        on_track = float(info.distance) <= track.track_width * 0.5
        if on_track:
            surface_normal = info.normal
        elif is_on_floor():
            surface_normal = get_floor_normal()
    _align_to_surface(surface_normal, delta)

    var accelerating: bool = Input.is_action_pressed(&"accelerate")
    var braking_pressed: bool = Input.is_action_pressed(&"brake")
    var handbrake: bool = accelerating and braking_pressed
    var throttle: float = Input.get_axis(&"brake", &"accelerate")
    var forward: Vector3 = -global_transform.basis.z
    var motion_velocity: Vector3 = velocity
    speed = motion_velocity.dot(forward)

    var steering_target: float = Input.get_axis(&"steer_left", &"steer_right")
    var steering_response: float = STEERING_RESPONSE if absf(steering_target) > 0.01 else STEERING_CENTER_RESPONSE
    if handbrake and absf(steering_target) > 0.01:
        steering_response *= 1.35
    var steering_weight: float = 1.0 - exp(-steering_response * delta)
    _steering = lerpf(_steering, steering_target, steering_weight)
    if absf(_steering) < 0.001:
        _steering = 0.0

    if handbrake:
        speed = move_toward(speed, 0.0, handbrake_drag * delta)
    elif throttle > 0.0:
        if speed < 0.0:
            speed = move_toward(speed, 0.0, braking * delta)
        else:
            speed = move_toward(speed, max_speed, acceleration * delta)
    elif throttle < 0.0:
        if speed > 0.0:
            speed = move_toward(speed, 0.0, braking * delta)
        else:
            speed = move_toward(speed, -max_reverse_speed, reverse_acceleration * delta)
    else:
        speed = move_toward(speed, 0.0, friction * delta)

    var loose_surface: bool = on_track and track != null and track.loose_surface
    if on_track:
        speed = clampf(speed, -max_reverse_speed, max_speed)
        if loose_surface:
            speed = move_toward(speed, 0.0, rolling_resistance * delta)
    else:
        speed = move_toward(speed, 0.0, offroad_drag * delta)
        speed = clampf(speed, -offroad_max_speed, offroad_max_speed)

    if absf(speed) > 0.05:
        var speed_ratio: float = clampf(absf(speed) / max_speed, 0.0, 1.0)
        var steering_strength: float = clampf(absf(speed) / 3.0, 0.0, 1.0)
        if handbrake:
            steering_strength *= lerpf(1.0, 0.9, speed_ratio) * DRIFT_TURN_MULTIPLIER
        else:
            steering_strength *= lerpf(1.0, 0.75, speed_ratio)
        var steering_angle: float = -_steering * turn_rate * steering_strength * signf(speed) * delta
        global_transform.basis = Basis(surface_normal, steering_angle) * global_transform.basis

    forward = -global_transform.basis.z
    var longitudinal_speed: float = motion_velocity.dot(forward)
    var lateral_velocity: Vector3 = motion_velocity - forward * longitudinal_speed
    var grip: float = loose_grip if loose_surface else normal_grip
    if handbrake:
        grip = drift_grip
    elif not on_track:
        grip = offroad_grip
    lateral_velocity *= exp(-grip * delta)
    motion_velocity = forward * speed + lateral_velocity

    if is_on_floor():
        motion_velocity.y -= 0.6
    else:
        motion_velocity.y -= GRAVITY * delta
    velocity = motion_velocity
    move_and_slide()
    _is_drifting = handbrake and _horizontal_speed() > DRIFT_MIN_SPEED and get_drift_angle() > 3.0

    if global_position.y < RaceTrack.GROUND_Y - 20.0 and track != null:
        reset_to(track.get_start_transform())


func _align_to_surface(surface_normal: Vector3, delta: float) -> void:
    if surface_normal.length_squared() < 0.5:
        return
    var normal: Vector3 = surface_normal.normalized()
    var forward: Vector3 = -global_transform.basis.z
    forward -= normal * forward.dot(normal)
    if forward.length_squared() < 0.001:
        return
    forward = forward.normalized()

    var backward: Vector3 = -forward
    var right: Vector3 = normal.cross(backward).normalized()
    var up: Vector3 = backward.cross(right).normalized()
    var target_basis: Basis = Basis(right, up, backward)
    var current_rotation: Quaternion = global_transform.basis.get_rotation_quaternion()
    var target_rotation: Quaternion = target_basis.get_rotation_quaternion()
    var weight: float = 1.0 - exp(-10.0 * delta)
    global_transform.basis = Basis(current_rotation.slerp(target_rotation, weight))


func reset_to(new_transform: Transform3D) -> void:
    global_transform = new_transform
    velocity = Vector3.ZERO
    speed = 0.0
    _steering = 0.0
    _is_drifting = false
    reset_physics_interpolation()


func get_speed_kmh() -> float:
    return velocity.length() * 3.6


func get_drift_angle() -> float:
    var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    var forward: Vector3 = -global_transform.basis.z
    forward.y = 0.0
    if horizontal_velocity.length_squared() < 0.01 or forward.length_squared() < 0.01:
        return 0.0
    forward = forward.normalized()
    var alignment: float = clampf(horizontal_velocity.normalized().dot(forward), -1.0, 1.0)
    return rad_to_deg(acos(alignment))


func is_drifting() -> bool:
    return _is_drifting


func _horizontal_speed() -> float:
    return Vector2(velocity.x, velocity.z).length()


func _build_collision() -> void:
    _collision = CollisionShape3D.new()
    _collision_shape = CapsuleShape3D.new()
    _collision.shape = _collision_shape
    add_child(_collision)


func _update_collision_shape() -> void:
    # A rounded, lengthwise capsule will not snag on elevated road triangle edges.
    if car_style == CarStyle.RALLY:
        _collision_shape.radius = 0.9
        _collision_shape.height = 4.2
    else:
        _collision_shape.radius = 0.8
        _collision_shape.height = 4.4
    _collision.rotation = Vector3(PI * 0.5, 0.0, 0.0)
    _collision.position = Vector3(0.0, _collision_shape.radius, 0.0)


func _build_race_car() -> void:
    var body: StandardMaterial3D = _make_material(Color("d94b3d"), 0.35, 0.3)
    var dark: StandardMaterial3D = _make_material(Color("17191d"), 0.1, 0.8)
    var glass: StandardMaterial3D = _make_material(Color("203b52"), 0.5, 0.15)
    var silver: StandardMaterial3D = _make_material(Color("d9e1e8"), 0.8, 0.25)
    var white: StandardMaterial3D = _make_material(Color("f4f4f4"), 0.1, 0.5)

    _add_box(Vector3(1.8, 0.18, 4.2), Vector3(0.0, 0.34, 0.0), dark)
    _add_box(Vector3(1.2, 0.42, 2.5), Vector3(0.0, 0.55, 0.25), body)
    var nose: MeshInstance3D = _add_box(Vector3(1.05, 0.24, 1.55), Vector3(0.0, 0.48, -1.55), body)
    nose.rotation.x = -0.12
    _add_box(Vector3(0.32, 0.035, 2.7), Vector3(0.0, 0.79, -0.45), white)

    for side in [-1.0, 1.0]:
        _add_box(Vector3(0.45, 0.35, 1.8), Vector3(side * 0.85, 0.5, 0.25), body)
        _add_box(Vector3(0.12, 0.32, 0.55), Vector3(side * 1.1, 0.52, -2.12), dark)
        _add_box(Vector3(0.12, 0.42, 0.55), Vector3(side * 1.0, 1.22, 1.85), body)
        _add_box(Vector3(0.18, 0.12, 0.28), Vector3(side * 0.78, 1.0, -0.45), dark)

    _add_box(Vector3(0.85, 0.55, 0.95), Vector3(0.0, 0.93, 0.05), glass)
    _add_box(Vector3(0.95, 0.1, 0.12), Vector3(0.0, 1.25, -0.42), dark)
    for side in [-1.0, 1.0]:
        _add_box(Vector3(0.1, 0.1, 0.85), Vector3(side * 0.48, 1.22, 0.05), dark)

    _add_box(Vector3(2.2, 0.12, 0.55), Vector3(0.0, 0.34, -2.15), dark)
    _add_box(Vector3(2.0, 0.14, 0.5), Vector3(0.0, 1.35, 1.85), body)
    for side in [-1.0, 1.0]:
        _add_box(Vector3(0.1, 0.65, 0.12), Vector3(side * 0.55, 1.0, 1.8), dark)

    for x in [-1.0, 1.0]:
        for z in [-1.35, 1.35]:
            _add_wheel(Vector3(x, 0.43, z), 0.43, 0.34, dark, silver)

    var headlights: StandardMaterial3D = _emissive_material(Color("fff3b0"), 1.0)
    var taillights: StandardMaterial3D = _emissive_material(Color("ff3328"), 0.8)
    for side in [-1.0, 1.0]:
        _add_box(Vector3(0.28, 0.12, 0.08), Vector3(side * 0.35, 0.55, -2.31), headlights)
        _add_box(Vector3(0.3, 0.14, 0.08), Vector3(side * 0.45, 0.65, 2.08), taillights)


func _build_rally_car() -> void:
    var body: StandardMaterial3D = _make_material(Color("2f6fb3"), 0.25, 0.4)
    var accent: StandardMaterial3D = _make_material(Color("f2c14e"), 0.15, 0.45)
    var dark: StandardMaterial3D = _make_material(Color("17191d"), 0.1, 0.85)
    var glass: StandardMaterial3D = _make_material(Color("203b52"), 0.45, 0.2)
    var silver: StandardMaterial3D = _make_material(Color("d9e1e8"), 0.75, 0.3)

    _add_box(Vector3(1.9, 0.25, 3.9), Vector3(0.0, 0.5, 0.0), dark)
    _add_box(Vector3(1.9, 0.65, 3.8), Vector3(0.0, 0.82, 0.0), body)
    _add_box(Vector3(1.65, 0.75, 1.9), Vector3(0.0, 1.35, 0.25), body)
    _add_box(Vector3(1.8, 0.25, 1.2), Vector3(0.0, 1.12, -1.35), body)
    _add_box(Vector3(1.75, 0.16, 2.0), Vector3(0.0, 1.82, 0.25), accent)

    var windshield: MeshInstance3D = _add_box(Vector3(1.45, 0.55, 0.08), Vector3(0.0, 1.48, -0.73), glass)
    windshield.rotation.x = -0.22
    for side in [-1.0, 1.0]:
        _add_box(Vector3(0.06, 0.5, 1.2), Vector3(side * 0.84, 1.48, 0.25), glass)
        _add_box(Vector3(0.05, 0.18, 2.8), Vector3(side * 0.96, 0.88, 0.0), accent)
        _add_box(Vector3(0.5, 0.5, 0.08), Vector3(side * 1.05, 0.38, 1.75), dark)

    _add_box(Vector3(1.8, 0.12, 0.12), Vector3(0.0, 0.72, -2.05), silver)
    for side in [-1.0, 1.0]:
        _add_box(Vector3(0.12, 0.7, 0.12), Vector3(side * 0.65, 0.78, -2.05), silver)

    _add_box(Vector3(1.2, 0.18, 0.25), Vector3(0.0, 2.0, -0.55), dark)
    var lamps: StandardMaterial3D = _emissive_material(Color("fff3b0"), 1.2)
    for x in [-0.45, -0.15, 0.15, 0.45]:
        _add_box(Vector3(0.2, 0.16, 0.08), Vector3(x, 2.06, -0.7), lamps)

    for x in [-1.05, 1.05]:
        for z in [-1.3, 1.3]:
            _add_wheel(Vector3(x, 0.55, z), 0.55, 0.42, dark, silver)

    _add_cylinder(0.55, 0.35, Vector3(0.0, 1.05, 2.0), dark, Vector3(PI * 0.5, 0.0, 0.0), 16)
    _add_cylinder(0.28, 0.37, Vector3(0.0, 1.05, 2.0), silver, Vector3(PI * 0.5, 0.0, 0.0), 16)

    var taillights: StandardMaterial3D = _emissive_material(Color("ff3328"), 0.8)
    for side in [-1.0, 1.0]:
        _add_box(Vector3(0.3, 0.2, 0.08), Vector3(side * 0.65, 0.95, 1.94), taillights)


func _make_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = roughness
    material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
    return material


func _emissive_material(color: Color, energy: float) -> StandardMaterial3D:
    var material: StandardMaterial3D = _make_material(color, 0.0, 0.3)
    material.emission_enabled = true
    material.emission = color
    material.emission_energy_multiplier = energy
    return material


func _add_box(size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
    var box: BoxMesh = BoxMesh.new()
    box.size = size
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.mesh = box
    instance.material_override = material
    instance.position = pos
    _visuals.add_child(instance)
    return instance


func _add_cylinder(radius: float, height: float, pos: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO, segments: int = 16) -> MeshInstance3D:
    var cylinder: CylinderMesh = CylinderMesh.new()
    cylinder.top_radius = radius
    cylinder.bottom_radius = radius
    cylinder.height = height
    cylinder.radial_segments = segments
    cylinder.rings = 1

    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.mesh = cylinder
    instance.material_override = material
    instance.position = pos
    instance.rotation = rotation
    _visuals.add_child(instance)
    return instance


func _add_wheel(pos: Vector3, radius: float, width: float, tire_material: Material, rim_material: Material) -> void:
    var rotation: Vector3 = Vector3(0.0, 0.0, PI * 0.5)
    _add_cylinder(radius, width, pos, tire_material, rotation, 16)
    _add_cylinder(radius * 0.55, width * 1.08, pos, rim_material, rotation, 12)
    _add_cylinder(radius * 0.16, width * 1.15, pos, tire_material, rotation, 10)
