class_name RacerCar
extends CharacterBody3D

enum CarStyle { RACE, RALLY, PITANGA, FACHO, SERRANO, BAIXIO }

const STEERING_RESPONSE: float = 6.0
const STEERING_CENTER_RESPONSE: float = 8.0
const DRIFT_MIN_SPEED: float = 4.0
const NORMAL_YAW_LIMIT: float = 1.40
const REVERSE_YAW_LIMIT: float = 2.4
const NORMAL_SLIP_LIMIT: float = 18.0
const GRAVITY: float = 18.0
const GROUND_CONTACT_GRACE: float = 0.08
const GROUND_NORMAL_MAX_STEP_DEG: float = 20.0
const VISUAL_STEERING_ANGLE: float = 0.32
const TEST_STEERING_MIN_DEG: float = 20.0
const TEST_STEERING_MAX_DEG: float = 50.0
const TEST_GRIP_MIN_PERCENT: float = 50.0
const TEST_GRIP_MAX_PERCENT: float = 150.0
const TEST_GRIP_STEP_PERCENT: float = 5.0
const RACE_CAR_MODEL: PackedScene = preload("res://assets/models/race_car.glb")
const FEMALE_DRIVER_MODEL: PackedScene = preload("res://assets/models/driver_female.glb")


class WheelState:
    var code: String
    var pivot: Node3D
    var spin_node: Node3D
    var rest_position: Vector3
    var radius: float
    var front: bool
    var side: float
    var travel: float = 0.0
    var travel_velocity: float = 0.0
    var compression: float = 0.0
    var load: float = 0.25
    var grounded: bool = false
    var spin_angle: float = 0.0

    func _init(
        p_code: String,
        p_pivot: Node3D,
        p_spin_node: Node3D,
        p_rest_position: Vector3,
        p_radius: float,
        p_front: bool,
        p_side: float
    ) -> void:
        code = p_code
        pivot = p_pivot
        spin_node = p_spin_node
        rest_position = p_rest_position
        radius = p_radius
        front = p_front
        side = p_side


var track: RaceTrack
var car_style: int = CarStyle.SERRANO
var avatar_type: int = PlayerAvatar.Type.FEMALE
var speed: float = 0.0
var max_speed: float = 48.0
var max_reverse_speed: float = 8.0
var offroad_max_speed: float = 8.0
var acceleration: float = 13.5
var reverse_acceleration: float = 9.0
var braking: float = 24.0
var offroad_drag: float = 12.0
var rolling_resistance: float = 0.8
var aerodynamic_drag: float = 0.0022
var coasting_deceleration: float = 2.2
var deceleration_steering_boost: float = 0.12
var deceleration_grip_boost: float = 0.12
var deceleration_stiffness_boost: float = 0.15
var mass: float = 780.0
var wheelbase: float = 2.7
var axle_track_width: float = 2.04
var cg_height: float = 0.48
var front_static_load: float = 0.46
var max_steer_angle: float = 0.54
var front_cornering_stiffness: float = 34.0
var rear_cornering_stiffness: float = 38.0
var suspension_stiffness: float = 90.0
var suspension_damping: float = 14.0
var max_suspension_compression: float = 0.22
var max_suspension_extension: float = 0.16
var road_surface_mu: float = 1.18
var loose_surface_mu: float = 0.92
var offroad_surface_mu: float = 0.48
var driver_position: Vector3 = Vector3(0.0, 0.72, 0.05)
var driver_scale: float = 1.0
var collision_radius: float = 0.8
var collision_height: float = 4.4
var strut_radius: float = 0.020

var _steering: float = 0.0
var _standard_max_steer_angle: float = 0.54
var _handling_test_active: bool = false
var _front_grip_scale: float = 1.0
var _rear_grip_scale: float = 1.0
var _grounded: bool = false
var _air_time: float = 0.0
var _off_floor_time: float = 0.0
var _last_ground_normal: Vector3 = Vector3.UP
var _landing_impact: float = 0.0
var _yaw_rate: float = 0.0
var _pitch_rate: float = 0.0
var _lateral_speed: float = 0.0
var _longitudinal_acceleration: float = 0.0
var _lateral_acceleration: float = 0.0
var _surface_mu: float = 1.0
var _surface_kind: String = "asphalt"
var _surface_label: String = "Asphalt"
var _surface_additional_drag: float = 0.0
var _surface_traction_scale: float = 1.0
var _surface_speed_scale: float = 1.0
var _front_load_ratio: float = 0.46
var _rear_load_ratio: float = 0.54
var _left_load_ratio: float = 0.5
var _right_load_ratio: float = 0.5
var _deceleration_assist: float = 0.0
var _body_impulse: float = 0.0
var _visuals: Node3D
var _body_visuals: Node3D
var _wheel_visuals: Node3D
var _driver: Node3D
var _collision: CollisionShape3D
var _collision_shape: CapsuleShape3D
var _wheel_states: Array[WheelState] = []
var _suspension_struts: Array[MeshInstance3D] = []


func _ready() -> void:
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    # Snap small mesh seams without gluing the car to the dedicated ramp lips.
    floor_snap_length = 0.50
    floor_constant_speed = true
    # Ramp end faces and containment banks are walls, not driveable floor.
    floor_max_angle = deg_to_rad(40.0)
    _build_collision()
    set_car_style(car_style)


func set_car_style(style: int) -> void:
    if style == car_style and _visuals != null:
        return
    car_style = style
    _configure_handling()
    _wheel_states.clear()
    _suspension_struts.clear()

    if _visuals != null:
        remove_child(_visuals)
        _visuals.queue_free()
        _driver = null
    _visuals = Node3D.new()
    _visuals.name = "CarVisuals"
    add_child(_visuals)
    _body_visuals = Node3D.new()
    _body_visuals.name = "SprungMass"
    _visuals.add_child(_body_visuals)
    _wheel_visuals = Node3D.new()
    _wheel_visuals.name = "UnsprungWheels"
    _visuals.add_child(_wheel_visuals)

    if CarCatalog.is_kayque_style(car_style):
        _build_kayque_car()
    elif car_style == CarStyle.RALLY:
        _build_rally_car()
    else:
        _build_race_car()
    _build_driver()
    _create_suspension_struts()
    _update_collision_shape()
    reset_to(global_transform)


func set_avatar(type: int) -> void:
    # The waitress is the only driver offered by the game.
    if type != PlayerAvatar.Type.FEMALE:
        return
    if type == avatar_type and is_instance_valid(_driver):
        return
    avatar_type = type
    if _visuals != null:
        _build_driver()
        reset_physics_interpolation()


func set_handling_test_active(value: bool) -> void:
    _handling_test_active = value
    if not value:
        max_steer_angle = _standard_max_steer_angle
        _front_grip_scale = 1.0
        _rear_grip_scale = 1.0
    _refresh_steering_visuals()


func set_handling_steering_degrees(value: float) -> void:
    max_steer_angle = deg_to_rad(clampf(value, TEST_STEERING_MIN_DEG, TEST_STEERING_MAX_DEG))
    _handling_test_active = true
    _refresh_steering_visuals()


func reset_handling_steering() -> void:
    max_steer_angle = _standard_max_steer_angle
    _refresh_steering_visuals()


func set_handling_grip_percent(front_percent: float, rear_percent: float) -> void:
    _front_grip_scale = clampf(front_percent, TEST_GRIP_MIN_PERCENT, TEST_GRIP_MAX_PERCENT) / 100.0
    _rear_grip_scale = clampf(rear_percent, TEST_GRIP_MIN_PERCENT, TEST_GRIP_MAX_PERCENT) / 100.0
    _handling_test_active = true


func reset_handling_grip() -> void:
    _front_grip_scale = 1.0
    _rear_grip_scale = 1.0


func get_front_grip_percent() -> float:
    return _front_grip_scale * 100.0


func get_rear_grip_percent() -> float:
    return _rear_grip_scale * 100.0


func get_standard_steering_degrees() -> float:
    return rad_to_deg(_standard_max_steer_angle)


func get_handling_steering_degrees() -> float:
    return rad_to_deg(max_steer_angle)


func is_handling_test_active() -> bool:
    return _handling_test_active


func _configure_handling() -> void:
    if car_style == CarStyle.RALLY:
        max_speed = 40.0
        max_reverse_speed = 8.0
        offroad_max_speed = 14.0
        acceleration = 11.5
        reverse_acceleration = 9.0
        braking = 22.0
        offroad_drag = 7.0
        rolling_resistance = 1.2
        aerodynamic_drag = 0.0022
        mass = 1150.0
        wheelbase = 2.6
        axle_track_width = 2.10
        cg_height = 0.62
        front_static_load = 0.50
        max_steer_angle = 0.62
        front_cornering_stiffness = 27.0
        rear_cornering_stiffness = 30.0
        suspension_stiffness = 72.0
        suspension_damping = 12.0
        max_suspension_compression = 0.30
        max_suspension_extension = 0.24
        road_surface_mu = 1.05
        loose_surface_mu = 0.82
        offroad_surface_mu = 0.48
        driver_position = Vector3(0.0, 0.92, -0.05)
        driver_scale = 0.9
        collision_radius = 0.9
        collision_height = 4.2
        strut_radius = 0.028
    else:
        max_speed = 48.0
        max_reverse_speed = 8.0
        offroad_max_speed = 8.0
        acceleration = 13.5
        reverse_acceleration = 9.0
        braking = 24.0
        offroad_drag = 12.0
        rolling_resistance = 0.8
        aerodynamic_drag = 0.0022
        mass = 780.0
        wheelbase = 2.7
        axle_track_width = 2.04
        cg_height = 0.48
        front_static_load = 0.46
        max_steer_angle = 0.54
        front_cornering_stiffness = 34.0
        rear_cornering_stiffness = 38.0
        suspension_stiffness = 90.0
        suspension_damping = 14.0
        max_suspension_compression = 0.22
        max_suspension_extension = 0.16
        road_surface_mu = 1.18
        loose_surface_mu = 0.92
        offroad_surface_mu = 0.48
        driver_position = Vector3(0.0, 0.72, 0.05)
        driver_scale = 1.0
        collision_radius = 0.8
        collision_height = 4.4
        strut_radius = 0.020

    var definition: Dictionary = CarCatalog.get_definition(car_style)
    if not definition.is_empty():
        var handling: Dictionary = definition.get("handling", {})
        for key in handling:
            set(StringName(key), handling[key])
        driver_position = definition.get("driver_position", driver_position)
        driver_scale = float(definition.get("driver_scale", driver_scale))
        collision_radius = float(definition.get("collision_radius", collision_radius))
        collision_height = float(definition.get("collision_height", collision_height))
        strut_radius = float(definition.get("strut_radius", strut_radius))

    _front_load_ratio = front_static_load
    _rear_load_ratio = 1.0 - front_static_load
    _left_load_ratio = 0.5
    _right_load_ratio = 0.5
    _standard_max_steer_angle = max_steer_angle


func _physics_process(delta: float) -> void:
    var on_track: bool = true
    var surface_info: Dictionary = {}
    if track != null:
        surface_info = track.get_surface_info(global_position)
        on_track = bool(surface_info.get("on_track", true))
    _surface_kind = str(surface_info.get("kind", "asphalt" if on_track else "offroad"))
    _surface_label = str(surface_info.get("label", "Asphalt" if on_track else "Offroad"))
    _surface_additional_drag = float(surface_info.get("additional_drag", 0.0))
    _surface_traction_scale = float(surface_info.get("traction_scale", 1.0))
    _surface_speed_scale = float(surface_info.get("speed_scale", 1.0))
    match _surface_kind:
        "dirt":
            _surface_mu = loose_surface_mu
        "grass", "sand", "offroad":
            _surface_mu = offroad_surface_mu
        _:
            _surface_mu = road_surface_mu
    _surface_mu *= float(surface_info.get("grip_scale", 1.0))

    var steering_target: float = Input.get_axis(&"steer_left", &"steer_right")
    var throttle: float = Input.get_axis(&"brake", &"accelerate")
    var steering_response: float = STEERING_RESPONSE if absf(steering_target) > 0.01 else STEERING_CENTER_RESPONSE
    if not _grounded:
        steering_response = 2.0
    _steering = lerpf(_steering, steering_target, 1.0 - exp(-steering_response * delta))
    if absf(_steering) < 0.001:
        _steering = 0.0

    var on_floor: bool = is_on_floor()
    if on_floor:
        var new_contact: bool = not _grounded
        _update_ground_normal(get_floor_normal(), new_contact)
        if new_contact:
            _on_landing(velocity)
        _off_floor_time = 0.0
        _grounded = true
    elif _grounded:
        _off_floor_time += delta
        if _off_floor_time >= GROUND_CONTACT_GRACE:
            _on_takeoff(velocity)
            _grounded = false
    # Only measured deceleration activates cornering assistance; downhill
    # acceleration therefore cannot trigger it. Low-grip surfaces scale it
    # down, and both activation and blend-out remain smooth on keyboard input.
    # This is normal cornering support, not a handbrake or controlled slide.
    var assist_target: float = 0.0
    if (
        _grounded
        and speed > DRIFT_MIN_SPEED
        and absf(_steering) > 0.05
        and _longitudinal_acceleration < -0.25
    ):
        if throttle < 0.0:
            assist_target = 1.0
        elif is_zero_approx(throttle):
            assist_target = 0.70
        assist_target *= clampf(_surface_mu / maxf(road_surface_mu, 0.001), 0.0, 1.0)
    _deceleration_assist = lerpf(
        _deceleration_assist, assist_target, 1.0 - exp(-6.0 * delta)
    )

    var was_grounded: bool = _grounded
    if _grounded:
        _air_time = 0.0
        _align_to_surface(_current_ground_normal(), delta)
        _update_grounded_motion(delta, on_track, throttle)
    else:
        _air_time += delta
        _update_airborne_motion(delta)

    var pre_move_velocity: Vector3 = velocity
    move_and_slide()
    var now_grounded: bool = is_on_floor()
    if now_grounded:
        var new_landing: bool = not was_grounded
        _update_ground_normal(get_floor_normal(), new_landing)
        _off_floor_time = 0.0
        if new_landing:
            _on_landing(pre_move_velocity)
        _grounded = true
    elif not was_grounded:
        _grounded = false
    # If contact was lost this tick, retain the logical grounded state during grace.

    _update_suspension(delta)
    _update_model_animation(delta)

    if global_position.y < RaceTrack.GROUND_Y - 20.0 and track != null:
        reset_to(track.get_start_transform())


func _update_ground_normal(candidate: Vector3, new_contact: bool) -> void:
    if candidate.length_squared() < 0.5:
        return
    var normal: Vector3 = candidate.normalized()
    var previous: Vector3 = _last_ground_normal.normalized()
    var continuous: bool = previous.dot(normal) >= cos(deg_to_rad(GROUND_NORMAL_MAX_STEP_DEG))
    # A lip or mesh seam must not replace a valid takeoff tangent. Genuine
    # new landings and ordinary continuous slope changes are always accepted.
    if new_contact or previous.length_squared() < 0.5 or continuous:
        _last_ground_normal = normal


func _current_ground_normal() -> Vector3:
    if _last_ground_normal.length_squared() > 0.5:
        return _last_ground_normal.normalized()
    return Vector3.UP


func _calculate_steer_angle() -> float:
    var steering_assist: float = 1.0 + deceleration_steering_boost * _deceleration_assist
    return _steering * max_steer_angle * steering_assist / (1.0 + absf(speed) * 0.035)


func _calculate_grip_limits() -> PackedFloat64Array:
    var load_sensitivity: float = 1.0 - minf(0.22, absf(_left_load_ratio - 0.5) * 0.44)
    var grip_assist: float = 1.0 + deceleration_grip_boost * _deceleration_assist
    var front_limit: float = _surface_mu * GRAVITY * _front_load_ratio * load_sensitivity \
        * grip_assist * _front_grip_scale
    var rear_limit: float = _surface_mu * GRAVITY * _rear_load_ratio * load_sensitivity \
        * grip_assist * _rear_grip_scale
    # Vector2 would round these limits to 32 bits and change default physics.
    return PackedFloat64Array([front_limit, rear_limit])


func _update_grounded_motion(delta: float, on_track: bool, throttle: float) -> void:
    var normal: Vector3 = _current_ground_normal()
    var forward: Vector3 = -global_transform.basis.z
    forward -= normal * forward.dot(normal)
    if forward.length_squared() < 0.001:
        forward = Vector3.FORWARD
    forward = forward.normalized()
    var right: Vector3 = forward.cross(normal).normalized()
    var previous_speed: float = speed
    speed = velocity.dot(forward)
    _lateral_speed = velocity.dot(right)
    var initial_projected_speed: float = speed
    var initial_projected_lateral: float = _lateral_speed

    if throttle > 0.0:
        if speed < -0.15:
            speed = move_toward(speed, 0.0, _braking_deceleration() * delta)
        else:
            var speed_ratio: float = clampf(speed / max_speed, 0.0, 1.25)
            var engine: float = acceleration * maxf(0.0, 1.0 - 0.65 * speed_ratio * speed_ratio)
            engine *= _surface_traction_scale
            speed += engine * delta
    elif throttle < 0.0:
        if speed > 0.15:
            speed = move_toward(speed, 0.0, _braking_deceleration() * delta)
        else:
            var reverse_ratio: float = clampf(absf(speed) / max_reverse_speed, 0.0, 1.0)
            speed -= reverse_acceleration * (1.0 - 0.65 * reverse_ratio) * delta
    else:
        # Moderate engine braking on lift-off, only a small fraction of the
        # service brake's deceleration. Low-grip surfaces also limit the
        # engine-braking force; rolling/aero drag is added below exactly once.
        var coasting_grip: float = clampf(_surface_mu / maxf(road_surface_mu, 0.001), 0.0, 1.0)
        speed = move_toward(speed, 0.0, coasting_deceleration * coasting_grip * delta)

    var slope_gravity: Vector3 = Vector3.DOWN - normal * Vector3.DOWN.dot(normal)
    speed += slope_gravity.dot(forward) * GRAVITY * delta
    var surface_drag: float = (0.0 if on_track else offroad_drag) + _surface_additional_drag
    # Rolling and aerodynamic drag are applied once for every throttle state.
    speed = _apply_drag(speed, delta, surface_drag)
    if on_track:
        var surface_speed_limit: float = max_speed * _surface_speed_scale
        if _surface_speed_scale >= 0.999:
            # Keep the original race-track clamp unchanged.
            speed = clampf(speed, -max_reverse_speed, max_speed)
        else:
            # Low-speed test surfaces slow the car progressively at their edge.
            if speed > surface_speed_limit:
                speed = move_toward(speed, surface_speed_limit, maxf(2.0, surface_drag) * delta)
            speed = maxf(speed, -max_reverse_speed)
    elif absf(speed) > offroad_max_speed:
        speed = move_toward(speed, signf(speed) * offroad_max_speed, offroad_drag * delta)
    _longitudinal_acceleration = clampf((speed - previous_speed) / maxf(delta, 0.001), -30.0, 20.0)
    _update_load_transfer()

    var steer_angle: float = _calculate_steer_angle()
    var planar_speed: float = sqrt(speed * speed + _lateral_speed * _lateral_speed)
    var slip_speed: float = maxf(planar_speed, 1.5)
    var travel_direction: float = signf(speed) if absf(speed) > 0.15 else 1.0
    var front_distance: float = wheelbase * 0.5
    var rear_distance: float = wheelbase * 0.5
    var front_slip: float = atan2(_lateral_speed - _yaw_rate * front_distance, slip_speed) \
        - steer_angle * travel_direction
    var rear_slip: float = atan2(_lateral_speed + _yaw_rate * rear_distance, slip_speed)
    var stiffness_assist: float = 1.0 + deceleration_stiffness_boost * _deceleration_assist
    var grip_limits: PackedFloat64Array = _calculate_grip_limits()
    var front_max: float = grip_limits[0]
    var rear_max: float = grip_limits[1]
    var front_stiffness: float = front_cornering_stiffness * stiffness_assist
    var rear_stiffness: float = rear_cornering_stiffness * stiffness_assist
    var front_force: float = -clampf(front_slip * front_stiffness, -front_max, front_max)
    var rear_force: float = -clampf(rear_slip * rear_stiffness, -rear_max, rear_max)
    var traction_speed: float = clampf(planar_speed / 3.0, 0.0, 1.0)
    front_force *= traction_speed
    rear_force *= traction_speed

    _lateral_speed += (front_force + rear_force) * delta
    _lateral_speed = clampf(_lateral_speed, -max_speed * 0.65, max_speed * 0.65)
    _lateral_acceleration = front_force + rear_force
    var yaw_inertia: float = wheelbase * wheelbase * 0.20
    _yaw_rate += (-front_force * front_distance + rear_force * rear_distance) / yaw_inertia * delta
    var yaw_damping: float = 0.85
    var yaw_limit: float = NORMAL_YAW_LIMIT
    if speed < -0.15:
        yaw_damping = 0.45
        yaw_limit = REVERSE_YAW_LIMIT
    _yaw_rate *= exp(-yaw_damping * delta)
    _yaw_rate = clampf(_yaw_rate, -yaw_limit, yaw_limit)
    if absf(speed) > 0.15:
        global_transform.basis = Basis(normal, _yaw_rate * delta) * global_transform.basis
    else:
        _yaw_rate = move_toward(_yaw_rate, 0.0, 5.0 * delta)
    _limit_slip_angle(normal, delta)

    # Apply only control deltas so contact state cannot rebuild and amplify
    # momentum. Without floor contact, preserve normal velocity for takeoff.
    velocity += forward * (speed - initial_projected_speed) \
        + right * (_lateral_speed - initial_projected_lateral)
    if is_on_floor():
        velocity -= normal * 0.65


func _limit_slip_angle(normal: Vector3, delta: float) -> void:
    # Keep the chassis aligned with travel instead of allowing a spin-out.
    if speed <= 0.15:
        return
    if absf(_steering) < 0.05 and absf(_yaw_rate) < 0.10:
        return
    var travel: Vector3 = velocity - normal * velocity.dot(normal)
    if travel.length_squared() < DRIFT_MIN_SPEED * DRIFT_MIN_SPEED:
        return
    var forward: Vector3 = -global_transform.basis.z
    forward -= normal * forward.dot(normal)
    if forward.length_squared() < 0.001:
        return
    travel = travel.normalized()
    forward = forward.normalized()
    var angle: float = forward.signed_angle_to(travel, normal)
    var limit: float = deg_to_rad(NORMAL_SLIP_LIMIT)
    if absf(angle) <= limit:
        return
    # signed_angle_to points toward the travel vector, so this correction
    # removes only excess slip while preserving the car's momentum.
    var excess: float = angle - signf(angle) * limit
    global_transform.basis = Basis(normal, excess) * global_transform.basis
    _yaw_rate *= exp(-8.0 * delta)


func _update_airborne_motion(delta: float) -> void:
    var forward: Vector3 = -global_transform.basis.z
    speed = velocity.dot(forward)
    velocity += Vector3.DOWN * GRAVITY * delta
    velocity *= exp(-0.015 * delta)

    # Only small aerodynamic moments are available once the tires leave the ground.
    _yaw_rate += -_steering * 0.22 * delta
    _yaw_rate *= exp(-0.20 * delta)
    _yaw_rate = clampf(_yaw_rate, -0.75, 0.75)
    global_transform.basis = Basis(Vector3.UP, _yaw_rate * delta) * global_transform.basis
    _pitch_rate += -forward.y * 0.32 * delta
    _pitch_rate *= exp(-0.15 * delta)
    _pitch_rate = clampf(_pitch_rate, -0.80, 0.80)
    var right: Vector3 = global_transform.basis.x.normalized()
    global_transform.basis = Basis(right, _pitch_rate * delta) * global_transform.basis
    _longitudinal_acceleration = 0.0
    _lateral_acceleration = 0.0


func _braking_deceleration() -> float:
    return minf(braking, _surface_mu * GRAVITY * 1.15)


func _apply_drag(value: float, delta: float, additional_drag: float) -> float:
    if absf(value) < 0.001:
        return 0.0
    var direction: float = signf(value)
    var drag: float = direction * (rolling_resistance + additional_drag) + aerodynamic_drag * value * absf(value)
    var result: float = value - drag * delta
    if signf(result) != direction:
        return 0.0
    return result


func _update_load_transfer() -> void:
    var measured_front: float = front_static_load
    var measured_left: float = 0.5
    if not _wheel_states.is_empty():
        var front_sum: float = 0.0
        var left_sum: float = 0.0
        for wheel in _wheel_states:
            if wheel.front:
                front_sum += wheel.load
            if wheel.side < 0.0:
                left_sum += wheel.load
        measured_front = lerpf(front_static_load, front_sum, 0.35)
        measured_left = lerpf(0.5, left_sum, 0.25)
    var longitudinal_transfer: float = clampf(
        _longitudinal_acceleration * cg_height / wheelbase / GRAVITY, -0.30, 0.30
    )
    var lateral_transfer: float = clampf(
        _lateral_acceleration * cg_height / axle_track_width / GRAVITY, -0.30, 0.30
    )
    _front_load_ratio = clampf(measured_front - longitudinal_transfer, 0.18, 0.82)
    _rear_load_ratio = 1.0 - _front_load_ratio
    _left_load_ratio = clampf(measured_left + lateral_transfer, 0.20, 0.80)
    _right_load_ratio = 1.0 - _left_load_ratio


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
    var weight: float = 1.0 - exp(-8.0 * delta)
    global_transform.basis = Basis(current_rotation.slerp(target_rotation, weight))


func _on_takeoff(pre_move_velocity: Vector3) -> void:
    _grounded = false
    _air_time = 0.0
    var normal: Vector3 = _last_ground_normal.normalized()
    var horizontal: Vector3 = Vector3(pre_move_velocity.x, 0.0, pre_move_velocity.z)
    if normal.y > 0.50 and horizontal.length_squared() > DRIFT_MIN_SPEED * DRIFT_MIN_SPEED:
        # A constrained car follows the ramp even when CharacterBody3D reports
        # a flattened post-contact velocity. Preserve that horizontal momentum
        # and restore the upward component of the actual ramp tangent.
        var tangent_y: float = -(horizontal.x * normal.x + horizontal.z * normal.z) / normal.y
        if tangent_y > 0.0:
            velocity.y = maxf(pre_move_velocity.y, tangent_y)
    var forward: Vector3 = -global_transform.basis.z
    _pitch_rate = clampf(forward.y * 0.12 + velocity.y * 0.008, -0.15, 0.30)
    _yaw_rate *= 0.85


func _on_landing(pre_move_velocity: Vector3) -> void:
    _grounded = true
    _off_floor_time = 0.0
    var normal: Vector3 = _current_ground_normal()
    _landing_impact = maxf(0.0, -pre_move_velocity.dot(normal))
    _body_impulse = clampf(_landing_impact * 0.025, 0.0, 0.18)
    for wheel in _wheel_states:
        wheel.travel_velocity += clampf(_landing_impact * 0.22, 0.0, 2.8)
    var speed_factor: float = maxf(0.82, 1.0 - _landing_impact * 0.012)
    var normal_velocity: float = velocity.dot(normal)
    var tangent_velocity: Vector3 = velocity - normal * normal_velocity
    velocity = tangent_velocity * speed_factor + normal * normal_velocity
    speed *= speed_factor
    _pitch_rate = 0.0
    _yaw_rate *= 0.65
    _air_time = 0.0


func reset_to(new_transform: Transform3D) -> void:
    global_transform = new_transform
    velocity = Vector3.ZERO
    speed = 0.0
    _lateral_speed = 0.0
    _steering = 0.0
    _grounded = false
    _air_time = 0.0
    _off_floor_time = 0.0
    _last_ground_normal = new_transform.basis.y.normalized()
    _landing_impact = 0.0
    _yaw_rate = 0.0
    _pitch_rate = 0.0
    _longitudinal_acceleration = 0.0
    _lateral_acceleration = 0.0
    _body_impulse = 0.0
    _front_load_ratio = front_static_load
    _rear_load_ratio = 1.0 - front_static_load
    _left_load_ratio = 0.5
    _right_load_ratio = 0.5
    _deceleration_assist = 0.0
    for wheel in _wheel_states:
        wheel.travel = 0.0
        wheel.travel_velocity = 0.0
        wheel.compression = 0.0
        wheel.load = 0.25
        wheel.grounded = false
    if _body_visuals != null:
        _body_visuals.transform = Transform3D.IDENTITY
    if track != null:
        # Keep the HUD correct even when a reset is issued while physics is
        # paused (for example, from a menu or a visual inspection harness).
        var reset_surface: Dictionary = track.get_surface_info(global_position)
        _surface_kind = str(reset_surface.get("kind", _surface_kind))
        _surface_label = str(reset_surface.get("label", _surface_label))

    # Refresh CharacterBody3D's internal contact state at the new transform.
    # A zero-motion query without snapping clears contacts from the old track;
    # restore the exact reset state afterwards so this cannot move the car.
    var snap_length: float = floor_snap_length
    floor_snap_length = 0.0
    move_and_slide()
    floor_snap_length = snap_length
    global_transform = new_transform
    velocity = Vector3.ZERO
    speed = 0.0
    reset_physics_interpolation()


func get_speed_kmh() -> float:
    return velocity.length() * 3.6


func get_surface_name() -> String:
    return _surface_label


func get_surface_kind() -> String:
    return _surface_kind


func get_drift_angle() -> float:
    var horizontal_velocity: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
    var forward: Vector3 = -global_transform.basis.z
    forward.y = 0.0
    if horizontal_velocity.length_squared() < 0.01 or forward.length_squared() < 0.01:
        return 0.0
    forward = forward.normalized()
    var alignment: float = clampf(horizontal_velocity.normalized().dot(forward), -1.0, 1.0)
    return rad_to_deg(acos(alignment))


func is_airborne() -> bool:
    return not _grounded


func get_air_time() -> float:
    return _air_time


func get_yaw_rate() -> float:
    return _yaw_rate


func get_load_distribution() -> Dictionary:
    return {
        "front": _front_load_ratio,
        "rear": _rear_load_ratio,
        "left": _left_load_ratio,
        "right": _right_load_ratio,
    }


func get_suspension_telemetry() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for wheel in _wheel_states:
        result.append({
            "code": wheel.code,
            "travel": wheel.travel,
            "compression": wheel.compression,
            "load": wheel.load,
            "grounded": wheel.grounded,
        })
    return result


func _update_suspension(delta: float) -> void:
    if _wheel_states.is_empty():
        return
    var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
    var up: Vector3 = global_transform.basis.y.normalized()
    var raw_loads: Array[float] = []
    var total_load: float = 0.0
    for wheel in _wheel_states:
        var local_start: Vector3 = wheel.rest_position + Vector3(0.0, 0.45, 0.0)
        var start: Vector3 = global_transform * local_start
        var rest_distance: float = local_start.y
        var ray_length: float = rest_distance + max_suspension_extension + 0.30
        var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
            start, start - up * ray_length
        )
        query.exclude = [get_rid()]
        var hit: Dictionary = space.intersect_ray(query)
        var target: float = -max_suspension_extension
        wheel.grounded = false
        if not hit.is_empty():
            var distance: float = start.distance_to(hit["position"])
            target = clampf(rest_distance - distance, -max_suspension_extension, max_suspension_compression)
            wheel.grounded = distance <= rest_distance + 0.12
        wheel.compression = target
        var spring_acceleration: float = (target - wheel.travel) * suspension_stiffness \
            - wheel.travel_velocity * suspension_damping
        wheel.travel_velocity += spring_acceleration * delta
        wheel.travel += wheel.travel_velocity * delta
        var limited_travel: float = clampf(wheel.travel, -max_suspension_extension, max_suspension_compression)
        if not is_equal_approx(limited_travel, wheel.travel):
            wheel.travel_velocity *= 0.20
        wheel.travel = limited_travel
        var load: float = maxf(0.02, 0.25 + wheel.travel * 1.6 + wheel.travel_velocity * 0.025)
        raw_loads.append(load)
        total_load += load
    for index in range(_wheel_states.size()):
        _wheel_states[index].load = raw_loads[index] / maxf(total_load, 0.001)


func _steering_visual_angle() -> float:
    if _handling_test_active:
        return _calculate_steer_angle()
    return _steering * VISUAL_STEERING_ANGLE


func _refresh_steering_visuals() -> void:
    var visual_angle: float = _steering_visual_angle()
    for wheel in _wheel_states:
        wheel.pivot.rotation.y = -visual_angle if wheel.front else 0.0


func _update_model_animation(delta: float) -> void:
    if _wheel_states.is_empty():
        return
    var average_travel: float = 0.0
    var visual_steering_angle: float = _steering_visual_angle()
    for wheel in _wheel_states:
        average_travel += wheel.travel
        wheel.spin_angle = fmod(wheel.spin_angle - speed * delta / wheel.radius, TAU)
        wheel.pivot.position = wheel.rest_position + Vector3(0.0, wheel.travel, 0.0)
        if wheel.front:
            wheel.pivot.rotation.y = -visual_steering_angle
        else:
            wheel.pivot.rotation.y = 0.0
        wheel.spin_node.rotation.x = wheel.spin_angle
    average_travel /= float(_wheel_states.size())

    var pitch_target: float = clampf(_longitudinal_acceleration * 0.0045, -0.065, 0.065)
    var roll_target: float = clampf(_lateral_acceleration * 0.0060, -0.075, 0.075)
    if not _grounded:
        pitch_target = 0.0
        roll_target = 0.0
    var weight: float = 1.0 - exp(-9.0 * delta)
    _body_visuals.rotation.x = lerp_angle(_body_visuals.rotation.x, pitch_target, weight)
    _body_visuals.rotation.z = lerp_angle(_body_visuals.rotation.z, roll_target, weight)
    _body_impulse *= exp(-7.0 * delta)
    _body_visuals.position.y = -average_travel * 0.18 - _body_impulse
    _update_suspension_struts()


func _build_collision() -> void:
    _collision = CollisionShape3D.new()
    _collision_shape = CapsuleShape3D.new()
    _collision.shape = _collision_shape
    add_child(_collision)


func _update_collision_shape() -> void:
    # A rounded, lengthwise capsule will not snag on elevated road triangle edges.
    _collision_shape.radius = collision_radius
    _collision_shape.height = collision_height
    _collision.rotation = Vector3(PI * 0.5, 0.0, 0.0)
    _collision.position = Vector3(0.0, _collision_shape.radius, 0.0)


func _build_driver() -> void:
    if is_instance_valid(_driver):
        if _driver.get_parent() != null:
            _driver.get_parent().remove_child(_driver)
        _driver.queue_free()

    _driver = Node3D.new()
    _driver.name = "DriverAvatar"
    _driver.set_meta("avatar_type", PlayerAvatar.Type.FEMALE)
    _driver.set_meta("adult_age", PlayerAvatar.ADULT_AGE)
    _body_visuals.add_child(_driver)
    _driver.position = driver_position

    var model: Node3D = FEMALE_DRIVER_MODEL.instantiate() as Node3D
    model.name = "DriverModel"
    model.scale = Vector3.ONE * driver_scale
    _driver.add_child(model)
    _configure_avatar_materials(model)

    # The detailed driver is intentionally excluded from the shadow pass.
    for part in _driver.find_children("*", "GeometryInstance3D", true, false):
        if part is GeometryInstance3D:
            part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _configure_avatar_materials(model: Node3D) -> void:
    for node in model.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance: MeshInstance3D = node as MeshInstance3D
        if mesh_instance == null or mesh_instance.mesh == null:
            continue
        for surface_index in range(mesh_instance.mesh.get_surface_count()):
            var material: Material = mesh_instance.mesh.surface_get_material(surface_index)
            var standard: StandardMaterial3D = material as StandardMaterial3D
            if standard != null:
                standard.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON


func _build_kayque_car() -> void:
    var definition: Dictionary = CarCatalog.get_definition(car_style)
    var packed: PackedScene = definition.get("scene") as PackedScene
    if packed == null:
        push_error("Missing Kayque car scene for style " + str(car_style))
        return

    var model: Node3D = packed.instantiate()
    model.name = "Kayque_" + str(definition.get("id", "car"))
    # Kayque authors meters, Y up, front +Z; Basic Racer drives toward -Z.
    model.rotation.y = PI
    model.set_meta("car_id", str(definition.get("id", "")))
    model.set_meta("source", "Kayque Rotondo - Rally Cars Low Poly 3D Models")
    model.set_meta("license", "CC0-1.0")
    _body_visuals.add_child(model)
    _configure_kayque_materials(model)

    var shadow: Node3D = model.find_child("Shadow", true, false) as Node3D
    if shadow != null:
        shadow.visible = false

    var wheel_radius: float = float(definition.get("wheel_radius", 0.30))
    for code in ["FL", "FR", "RL", "RR"]:
        var wheel: Node3D = model.find_child("Wheel_" + code, true, false) as Node3D
        if wheel == null or wheel.get_parent() != model:
            push_error("Kayque wheel is missing or has an unexpected parent: " + code)
            continue

        # The source wheel mesh is centered at its own origin. Move that origin
        # into an unsprung steering pivot, then spin a separate parent node.
        var normalized: Transform3D = model.transform * wheel.transform
        var pivot: Node3D = Node3D.new()
        pivot.name = "WheelPivot_" + code
        pivot.position = normalized.origin
        _wheel_visuals.add_child(pivot)
        var spin_node: Node3D = Node3D.new()
        spin_node.name = "WheelSpin_" + code
        pivot.add_child(spin_node)
        model.remove_child(wheel)
        spin_node.add_child(wheel)
        wheel.transform = Transform3D(normalized.basis, Vector3.ZERO)
        _register_wheel(
            code,
            pivot,
            spin_node,
            wheel_radius,
            code.begins_with("F"),
            -1.0 if code.ends_with("L") else 1.0
        )


func _configure_kayque_materials(model: Node3D) -> void:
    for node in model.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance: MeshInstance3D = node as MeshInstance3D
        if mesh_instance == null or mesh_instance.mesh == null:
            continue
        for surface_index in range(mesh_instance.mesh.get_surface_count()):
            var source: StandardMaterial3D = mesh_instance.get_active_material(surface_index) as StandardMaterial3D
            if source == null:
                continue
            var material: StandardMaterial3D = source.duplicate() as StandardMaterial3D
            material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
            if source.resource_name.begins_with("Glass"):
                # Retain the dark comic glass while making the waitress visible.
                material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
                material.albedo_color.a = 0.42
                material.metallic = 0.05
                material.roughness = 0.18
            mesh_instance.set_surface_override_material(surface_index, material)


func _build_race_car() -> void:
    var model: Node3D = RACE_CAR_MODEL.instantiate()
    model.name = "DetailedRaceCar"
    _body_visuals.add_child(model)

    for code in ["FL", "FR", "RL", "RR"]:
        var pivot: Node3D = model.find_child("WheelPivot_" + code, true, false) as Node3D
        var wheel: Node3D = model.find_child("Wheel_" + code, true, false) as Node3D
        if pivot == null or wheel == null:
            continue
        var world_transform: Transform3D = pivot.global_transform
        pivot.get_parent().remove_child(pivot)
        _wheel_visuals.add_child(pivot)
        pivot.global_transform = world_transform
        _register_wheel(code, pivot, wheel, 0.43, code.begins_with("F"), -1.0 if code.ends_with("L") else 1.0)


func _register_wheel(
    code: String,
    pivot: Node3D,
    spin_node: Node3D,
    radius: float,
    front: bool,
    side: float
) -> void:
    _wheel_states.append(WheelState.new(code, pivot, spin_node, pivot.position, radius, front, side))


func _build_rally_car() -> void:
    var body: StandardMaterial3D = _make_material(Color("2f6fb3"), 0.25, 0.4)
    var accent: StandardMaterial3D = _make_material(Color("f2c14e"), 0.15, 0.45)
    var dark: StandardMaterial3D = _make_material(Color("17191d"), 0.1, 0.85)
    var glass: StandardMaterial3D = _make_glass_material()
    var silver: StandardMaterial3D = _make_material(Color("d9e1e8"), 0.75, 0.3)

    _add_box(Vector3(1.9, 0.25, 3.9), Vector3(0.0, 0.5, 0.0), dark)
    _add_box(Vector3(1.9, 0.65, 3.8), Vector3(0.0, 0.82, 0.0), body)
    _add_box(Vector3(1.65, 0.18, 1.9), Vector3(0.0, 1.05, 0.25), body)
    for side in [-1.0, 1.0]:
        for z in [-0.62, 1.12]:
            _add_box(Vector3(0.1, 0.68, 0.1), Vector3(side * 0.76, 1.43, z), body)
    _add_box(Vector3(1.45, 0.5, 0.06), Vector3(0.0, 1.45, 1.17), glass)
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

    for data in [["FL", -1.05, -1.3], ["FR", 1.05, -1.3], ["RL", -1.05, 1.3], ["RR", 1.05, 1.3]]:
        _add_wheel(data[0], Vector3(data[1], 0.55, data[2]), 0.55, 0.42, dark, silver)

    _add_cylinder(0.55, 0.35, Vector3(0.0, 1.05, 2.0), dark, Vector3(PI * 0.5, 0.0, 0.0), 16)
    _add_cylinder(0.28, 0.37, Vector3(0.0, 1.05, 2.0), silver, Vector3(PI * 0.5, 0.0, 0.0), 16)

    var taillights: StandardMaterial3D = _emissive_material(Color("ff3328"), 0.8)
    for side in [-1.0, 1.0]:
        _add_box(Vector3(0.3, 0.2, 0.08), Vector3(side * 0.65, 0.95, 1.94), taillights)


func _create_suspension_struts() -> void:
    var material: StandardMaterial3D = _make_material(Color("d9e1e8"), 0.72, 0.28)
    for wheel in _wheel_states:
        var mesh: CylinderMesh = CylinderMesh.new()
        mesh.top_radius = strut_radius
        mesh.bottom_radius = mesh.top_radius
        mesh.height = 1.0
        mesh.radial_segments = 8
        mesh.rings = 1
        var strut: MeshInstance3D = MeshInstance3D.new()
        strut.name = "SuspensionStrut_" + wheel.code
        strut.mesh = mesh
        strut.material_override = material
        strut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _visuals.add_child(strut)
        _suspension_struts.append(strut)
    _update_suspension_struts()


func _update_suspension_struts() -> void:
    for index in range(mini(_wheel_states.size(), _suspension_struts.size())):
        var wheel: WheelState = _wheel_states[index]
        var strut: MeshInstance3D = _suspension_struts[index]
        var start: Vector3 = _body_visuals.transform * (wheel.rest_position + Vector3(0.0, 0.38, 0.0))
        var end: Vector3 = wheel.pivot.position
        var direction: Vector3 = end - start
        var length: float = direction.length()
        if length < 0.01:
            strut.visible = false
            continue
        strut.visible = true
        strut.position = (start + end) * 0.5
        strut.basis = Basis(Quaternion(Vector3.UP, direction / length))
        strut.scale = Vector3(1.0, length, 1.0)


func _make_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
    var material: StandardMaterial3D = StandardMaterial3D.new()
    material.albedo_color = color
    material.metallic = metallic
    material.roughness = roughness
    material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
    return material


func _make_glass_material() -> StandardMaterial3D:
    var color: Color = Color("203b52")
    color.a = 0.38
    var material: StandardMaterial3D = _make_material(color, 0.35, 0.15)
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    return material


func _emissive_material(color: Color, energy: float) -> StandardMaterial3D:
    var material: StandardMaterial3D = _make_material(color, 0.0, 0.3)
    material.emission_enabled = true
    material.emission = color
    material.emission_energy_multiplier = energy
    return material


func _add_box(size: Vector3, pos: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
    var box: BoxMesh = BoxMesh.new()
    box.size = size
    var instance: MeshInstance3D = MeshInstance3D.new()
    instance.mesh = box
    instance.material_override = material
    instance.position = pos
    var target_parent: Node3D = _body_visuals if parent == null else parent
    target_parent.add_child(instance)
    return instance


func _add_cylinder(
    radius: float,
    height: float,
    pos: Vector3,
    material: Material,
    rotation: Vector3 = Vector3.ZERO,
    segments: int = 16,
    parent: Node3D = null
) -> MeshInstance3D:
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
    var target_parent: Node3D = _body_visuals if parent == null else parent
    target_parent.add_child(instance)
    return instance


func _add_wheel(
    code: String,
    pos: Vector3,
    radius: float,
    width: float,
    tire_material: Material,
    rim_material: Material
) -> void:
    var pivot: Node3D = Node3D.new()
    pivot.name = "WheelPivot_" + code
    pivot.position = pos
    _wheel_visuals.add_child(pivot)
    var spin_node: Node3D = Node3D.new()
    spin_node.name = "Wheel_" + code
    pivot.add_child(spin_node)
    var rotation: Vector3 = Vector3(0.0, 0.0, PI * 0.5)
    _add_cylinder(radius, width, Vector3.ZERO, tire_material, rotation, 16, spin_node)
    _add_cylinder(radius * 0.55, width * 1.08, Vector3.ZERO, rim_material, rotation, 12, spin_node)
    _add_cylinder(radius * 0.16, width * 1.15, Vector3.ZERO, tire_material, rotation, 10, spin_node)
    _register_wheel(code, pivot, spin_node, radius, code.begins_with("F"), -1.0 if code.ends_with("L") else 1.0)
