class_name RacerCar
extends CharacterBody3D

const MAX_SPEED: float = 22.0
const MAX_REVERSE_SPEED: float = 8.0
const OFFROAD_MAX_SPEED: float = 8.0
const ACCELERATION: float = 13.0
const REVERSE_ACCELERATION: float = 9.0
const BRAKING: float = 24.0
const FRICTION: float = 7.0
const OFFROAD_DRAG: float = 12.0
const TURN_RATE: float = 1.75
const STEERING_RESPONSE: float = 6.0
const STEERING_CENTER_RESPONSE: float = 8.0
const NORMAL_GRIP: float = 14.0
const DRIFT_GRIP: float = 1.6
const OFFROAD_GRIP: float = 6.0
const HANDBRAKE_DRAG: float = 2.5
const DRIFT_TURN_MULTIPLIER: float = 1.45
const DRIFT_MIN_SPEED: float = 4.0
const GRAVITY: float = 18.0

var track: RaceTrack
var speed: float = 0.0
var _steering: float = 0.0
var _is_drifting: bool = false


func _ready() -> void:
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    floor_snap_length = 0.3
    floor_max_angle = deg_to_rad(45.0)
    _build_car()


func _physics_process(delta: float) -> void:
    var accelerating: bool = Input.is_action_pressed(&"accelerate")
    var braking: bool = Input.is_action_pressed(&"brake")
    var handbrake: bool = accelerating and braking
    var throttle: float = Input.get_axis(&"brake", &"accelerate")
    var forward: Vector3 = -global_transform.basis.z
    var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    speed = horizontal_velocity.dot(forward)

    var steering_target: float = Input.get_axis(&"steer_left", &"steer_right")
    var steering_response: float = STEERING_RESPONSE if absf(steering_target) > 0.01 else STEERING_CENTER_RESPONSE
    if handbrake and absf(steering_target) > 0.01:
        steering_response *= 1.35
    var steering_weight: float = 1.0 - exp(-steering_response * delta)
    _steering = lerpf(_steering, steering_target, steering_weight)
    if absf(_steering) < 0.001:
        _steering = 0.0

    if handbrake:
        speed = move_toward(speed, 0.0, HANDBRAKE_DRAG * delta)
    elif throttle > 0.0:
        if speed < 0.0:
            speed = move_toward(speed, 0.0, BRAKING * delta)
        else:
            speed = move_toward(speed, MAX_SPEED, ACCELERATION * delta)
    elif throttle < 0.0:
        if speed > 0.0:
            speed = move_toward(speed, 0.0, BRAKING * delta)
        else:
            speed = move_toward(speed, -MAX_REVERSE_SPEED, REVERSE_ACCELERATION * delta)
    else:
        speed = move_toward(speed, 0.0, FRICTION * delta)

    var on_track: bool = track == null or track.is_on_track(global_position)
    if on_track:
        speed = clampf(speed, -MAX_REVERSE_SPEED, MAX_SPEED)
    else:
        speed = move_toward(speed, 0.0, OFFROAD_DRAG * delta)
        speed = clampf(speed, -OFFROAD_MAX_SPEED, OFFROAD_MAX_SPEED)

    if absf(speed) > 0.05:
        var speed_ratio: float = clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
        var steering_strength: float = clampf(absf(speed) / 3.0, 0.0, 1.0)
        if handbrake:
            steering_strength *= lerpf(1.0, 0.9, speed_ratio) * DRIFT_TURN_MULTIPLIER
        else:
            steering_strength *= lerpf(1.0, 0.75, speed_ratio)
        var direction: float = signf(speed)
        rotation.y -= _steering * TURN_RATE * steering_strength * direction * delta

    forward = -global_transform.basis.z
    var longitudinal_speed: float = horizontal_velocity.dot(forward)
    var lateral_velocity: Vector3 = horizontal_velocity - forward * longitudinal_speed
    var grip: float = NORMAL_GRIP
    if handbrake:
        grip = DRIFT_GRIP
    elif not on_track:
        grip = OFFROAD_GRIP
    lateral_velocity *= exp(-grip * delta)
    horizontal_velocity = forward * speed + lateral_velocity
    velocity.x = horizontal_velocity.x
    velocity.z = horizontal_velocity.z

    if not is_on_floor():
        velocity.y -= GRAVITY * delta
    elif velocity.y < 0.0:
        velocity.y = -0.5

    move_and_slide()
    _is_drifting = handbrake and _horizontal_speed() > DRIFT_MIN_SPEED and get_drift_angle() > 3.0

    if global_position.y < -8.0 and track != null:
        reset_to(track.get_start_transform())


func reset_to(new_transform: Transform3D) -> void:
    global_transform = new_transform
    velocity = Vector3.ZERO
    speed = 0.0
    _steering = 0.0
    _is_drifting = false
    reset_physics_interpolation()


func get_speed_kmh() -> float:
    return _horizontal_speed() * 3.6


func get_drift_angle() -> float:
    var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    if horizontal_velocity.length_squared() < 0.01:
        return 0.0
    var forward: Vector3 = -global_transform.basis.z
    var alignment: float = clampf(horizontal_velocity.normalized().dot(forward), -1.0, 1.0)
    return rad_to_deg(acos(alignment))


func is_drifting() -> bool:
    return _is_drifting


func _horizontal_speed() -> float:
    return Vector2(velocity.x, velocity.z).length()


func _build_car() -> void:
    var collision: CollisionShape3D = CollisionShape3D.new()
    var shape: BoxShape3D = BoxShape3D.new()
    shape.size = Vector3(1.8, 1.2, 3.6)
    collision.shape = shape
    collision.position.y = 0.6
    add_child(collision)

    var body_material: StandardMaterial3D = _make_material(Color("c83c32"), 0.25, 0.35)
    var glass_material: StandardMaterial3D = _make_material(Color("263f52"), 0.45, 0.2)
    var wheel_material: StandardMaterial3D = _make_material(Color("17191d"), 0.0, 0.95)

    _add_box(Vector3(1.7, 0.5, 3.5), Vector3(0.0, 0.55, 0.0), body_material)
    _add_box(Vector3(1.35, 0.55, 1.65), Vector3(0.0, 0.95, 0.35), glass_material)
    _add_box(Vector3(1.4, 0.12, 1.5), Vector3(0.0, 1.25, 0.35), body_material)

    for x in [-0.92, 0.92]:
        for z in [-1.15, 1.15]:
            _add_wheel(Vector3(x, 0.38, z), wheel_material)

    var headlight_material: StandardMaterial3D = _make_material(Color("fff3b0"), 0.0, 0.3)
    headlight_material.emission_enabled = true
    headlight_material.emission = Color("fff3b0")
    headlight_material.emission_energy_multiplier = 1.0

    var taillight_material: StandardMaterial3D = _make_material(Color("ff3328"), 0.0, 0.35)
    taillight_material.emission_enabled = true
    taillight_material.emission = Color("ff3328")
    taillight_material.emission_energy_multiplier = 0.7

    for x in [-0.5, 0.5]:
        _add_box(Vector3(0.42, 0.18, 0.08), Vector3(x, 0.62, -1.79), headlight_material)
        _add_box(Vector3(0.42, 0.18, 0.08), Vector3(x, 0.62, 1.79), taillight_material)


func _make_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = roughness
    return material


func _add_box(size: Vector3, pos: Vector3, material: Material) -> void:
    var box: BoxMesh = BoxMesh.new()
    box.size = size
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.mesh = box
    instance.material_override = material
    instance.position = pos
    add_child(instance)


func _add_wheel(pos: Vector3, material: Material) -> void:
    var cylinder: CylinderMesh = CylinderMesh.new()
    cylinder.top_radius = 0.38
    cylinder.bottom_radius = 0.38
    cylinder.height = 0.28
    cylinder.radial_segments = 16
    cylinder.rings = 1

    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.mesh = cylinder
    instance.material_override = material
    instance.position = pos
    instance.rotation.z = PI * 0.5
    add_child(instance)
