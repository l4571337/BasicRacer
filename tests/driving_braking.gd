extends SceneTree

var world: Node3D
var car: RacerCar
var failures: Array[String] = []
var deceleration_tuning: Dictionary = {}


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("BRAKING_CHECK_FAILED ", message)


func _initialize() -> void:
    call_deferred("_run")


func release_inputs() -> void:
    for action in [&"accelerate", &"brake", &"steer_left", &"steer_right"]:
        Input.action_release(action)


func physics_frames(count: int) -> void:
    for frame in range(count):
        await physics_frame


func create_car(style: int) -> void:
    release_inputs()
    world = Node3D.new()
    root.add_child(world)
    var ground: StaticBody3D = StaticBody3D.new()
    var collision: CollisionShape3D = CollisionShape3D.new()
    var shape: BoxShape3D = BoxShape3D.new()
    shape.size = Vector3(500.0, 0.2, 500.0)
    collision.shape = shape
    collision.position = Vector3(0.0, -1.1, 0.0)
    ground.add_child(collision)
    world.add_child(ground)
    car = RacerCar.new()
    car.car_style = style
    world.add_child(car)
    car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.92, 0.0)))
    await physics_frames(30)


func capture_deceleration_tuning() -> void:
    deceleration_tuning.clear()
    for key in [
        "coasting_deceleration",
        "deceleration_steering_boost",
        "deceleration_grip_boost",
        "deceleration_stiffness_boost",
    ]:
        deceleration_tuning[key] = car.get(key)


func set_deceleration_tuning(enabled: bool) -> void:
    for key in deceleration_tuning:
        car.set(StringName(key), float(deceleration_tuning[key]) if enabled else 0.0)


func reset_car() -> void:
    release_inputs()
    car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.92, 0.0)))
    await physics_frames(30)


func prepare_corner(steering_strength: float = 1.0) -> void:
    Input.action_press(&"accelerate")
    await physics_frames(120)
    Input.action_press(&"steer_right", steering_strength)
    await physics_frames(30)


func measure(mode: String, frames: int) -> Dictionary:
    var start_forward: Vector3 = -car.global_transform.basis.z
    var start_speed: float = car.speed
    var start_horizontal_speed: float = Vector2(car.velocity.x, car.velocity.z).length()
    var maximum_drift: float = 0.0
    var maximum_yaw: float = 0.0
    var maximum_roll: float = 0.0
    var airborne: bool = false
    var travel_heading: float = 0.0
    var travel_arc: float = 0.0
    var path_length: float = 0.0
    var previous_travel: Vector3 = Vector3(car.velocity.x, 0.0, car.velocity.z)
    var previous_position: Vector3 = car.global_position
    for frame in range(frames):
        await physics_frame
        maximum_drift = maxf(maximum_drift, car.get_drift_angle())
        maximum_yaw = maxf(maximum_yaw, absf(car.get_yaw_rate()))
        maximum_roll = maxf(maximum_roll, absf(car._body_visuals.rotation.z))
        if not car._grounded:
            airborne = true
        var current_travel: Vector3 = Vector3(car.velocity.x, 0.0, car.velocity.z)
        if previous_travel.length_squared() > 0.04 and current_travel.length_squared() > 0.04:
            var frame_turn: float = rad_to_deg(
                previous_travel.normalized().signed_angle_to(current_travel.normalized(), Vector3.UP)
            )
            travel_heading += frame_turn
            travel_arc += absf(frame_turn)
        path_length += Vector2(
            car.global_position.x - previous_position.x,
            car.global_position.z - previous_position.z
        ).length()
        previous_travel = current_travel
        previous_position = car.global_position
    var end_forward: Vector3 = -car.global_transform.basis.z
    var heading: float = rad_to_deg(start_forward.signed_angle_to(end_forward, Vector3.UP))
    var curvature: float = deg_to_rad(travel_arc) / maxf(path_length, 0.001)
    return {
        "mode": mode,
        "start_speed": start_speed,
        "start_horizontal_speed": start_horizontal_speed,
        "horizontal_speed": Vector2(car.velocity.x, car.velocity.z).length(),
        "max_drift": maximum_drift,
        "max_yaw": maximum_yaw,
        "heading": heading,
        "travel_heading": travel_heading,
        "travel_arc": travel_arc,
        "path_length": path_length,
        "curvature": curvature,
        "max_roll": maximum_roll,
        "airborne": airborne,
        "final_drift": car.get_drift_angle(),
        "speed": car.speed,
        "final_position": car.global_position,
        "final_velocity": car.velocity,
    }


func print_result(style: int, result: Dictionary) -> void:
    var mode: String = str(result.mode)
    print(
        "BRAKING_TELEMETRY ", CarCatalog.get_car_name(style), " ", mode,
        " start_speed=", result.start_speed,
        " final_speed=", result.speed,
        " max_drift=", result.max_drift,
        " max_yaw=", result.max_yaw,
        " heading=", result.heading,
        " travel_heading=", result.travel_heading,
        " curvature=", result.curvature,
        " horizontal_speed=", result.horizontal_speed,
        " max_roll=", result.max_roll,
        " airborne=", result.airborne,
        " final_drift=", result.final_drift
    )
    var label: String = CarCatalog.get_car_name(style) + " " + mode
    check(not bool(result.airborne), label + ": braking or cornering became airborne")
    check(float(result.max_roll) <= 0.08, label + ": body roll exceeded the normal limit")
    if mode in ["straight", "coast_straight"]:
        if mode == "straight":
            check(float(result.speed) < float(result.start_speed) - 1.0, label + ": service brake did not slow the car")
        else:
            check(float(result.speed) < float(result.start_speed) - 0.5, label + ": coasting did not slow the car")
            check(float(result.speed) > 0.0, label + ": coasting unexpectedly reached reverse")
        check(float(result.max_drift) < 1.0, label + ": straight braking produced slip")
        return
    check(float(result.max_drift) <= 18.5, label + ": normal slip limit exceeded")
    check(float(result.max_yaw) <= 1.45, label + ": normal yaw limit exceeded")
    if mode == "service_corner":
        check(float(result.speed) < float(result.start_speed) - 0.5, label + ": corner braking did not slow the car")
        check(float(result.speed) > 0.0, label + ": short corner braking unexpectedly reached reverse")


func run_mode(style: int, mode: String, steering_strength: float = 1.0) -> Dictionary:
    await reset_car()
    var frames: int = 45
    if mode in ["straight", "coast_straight"]:
        Input.action_press(&"accelerate")
        await physics_frames(120)
        Input.action_release(&"accelerate")
        if mode == "straight":
            Input.action_press(&"brake")
    else:
        await prepare_corner(steering_strength)
        match mode:
            "service_corner":
                Input.action_release(&"accelerate")
                Input.action_press(&"brake")
                frames = 30
            "coast_corner":
                Input.action_release(&"accelerate")
            "combined":
                # Accelerate remains held. With no slide shortcut, equal
                # accelerate/brake strengths must produce the same zero throttle
                # as the coast_corner control case.
                Input.action_press(&"brake")
    var result: Dictionary = await measure(mode, frames)
    release_inputs()
    print_result(style, result)
    return result


func check_assist_transition() -> void:
    var label: String = CarCatalog.get_car_name(car.car_style)
    await reset_car()
    Input.action_press(&"accelerate")
    Input.action_press(&"steer_right", 0.20)
    await physics_frames(120)
    Input.action_release(&"accelerate")
    await physics_frames(30)
    var active: float = car._deceleration_assist
    # Simulate a downhill tick where gravity wins over coasting drag. The
    # positive measured acceleration must remove the assistance target.
    car._longitudinal_acceleration = 1.0
    await physics_frame
    var acceleration_gated: float = car._deceleration_assist
    check(acceleration_gated < active, label + ": positive acceleration did not gate cornering assistance")
    Input.action_press(&"accelerate")
    await physics_frames(30)
    var residual: float = car._deceleration_assist
    release_inputs()
    check(active > 0.05, label + ": deceleration assistance did not activate")
    check(residual < active * 0.10, label + ": assistance did not blend out after power was reapplied")
    check(residual < 0.05, label + ": assistance remained active after the blend-out interval")
    print(
        "ASSIST_TRANSITION ", label,
        " active=", active,
        " acceleration_gated=", acceleration_gated,
        " residual=", residual
    )


func _run() -> void:
    check(not InputMap.has_action(&"slide"), "Removed Slide input action still exists")
    for action in [&"accelerate", &"brake", &"steer_left", &"steer_right"]:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
    for style in [RacerCar.CarStyle.PITANGA, RacerCar.CarStyle.FACHO, RacerCar.CarStyle.SERRANO, RacerCar.CarStyle.BAIXIO]:
        await create_car(style)
        capture_deceleration_tuning()

        set_deceleration_tuning(false)
        var baseline_coast_straight: Dictionary = await run_mode(style, "coast_straight")
        var baseline_normal: Dictionary = await run_mode(style, "normal")
        var baseline_service: Dictionary = await run_mode(style, "service_corner")
        var baseline_coast: Dictionary = await run_mode(style, "coast_corner")
        var baseline_light_service: Dictionary = await run_mode(style, "service_corner", 0.20)
        var baseline_light_coast: Dictionary = await run_mode(style, "coast_corner", 0.20)

        set_deceleration_tuning(true)
        var straight: Dictionary = await run_mode(style, "straight")
        var coast_straight: Dictionary = await run_mode(style, "coast_straight")
        var normal: Dictionary = await run_mode(style, "normal")
        var service: Dictionary = await run_mode(style, "service_corner")
        var coast: Dictionary = await run_mode(style, "coast_corner")
        var combined: Dictionary = await run_mode(style, "combined")
        var light_service: Dictionary = await run_mode(style, "service_corner", 0.20)
        var light_coast: Dictionary = await run_mode(style, "coast_corner", 0.20)

        var label: String = CarCatalog.get_car_name(style)
        var measurement_seconds: float = 45.0 / 60.0
        var baseline_coast_deceleration: float = (
            float(baseline_coast_straight.start_horizontal_speed) - float(baseline_coast_straight.horizontal_speed)
        ) / measurement_seconds
        var coast_deceleration: float = (
            float(coast_straight.start_horizontal_speed) - float(coast_straight.horizontal_speed)
        ) / measurement_seconds
        var brake_deceleration: float = (
            float(straight.start_horizontal_speed) - float(straight.horizontal_speed)
        ) / measurement_seconds
        check(
            coast_deceleration > baseline_coast_deceleration + 1.5,
            label + ": lift-off did not add moderate engine braking"
        )
        check(
            coast_deceleration < brake_deceleration * 0.45,
            label + ": lift-off deceleration is too close to service braking"
        )
        check(
            float(coast.horizontal_speed) < float(baseline_coast.horizontal_speed) - 0.5,
            label + ": lift-off cornering did not slow the car"
        )
        check(
            float(coast.curvature) > float(baseline_coast.curvature) * 1.05,
            label + ": lift-off did not improve the traveled cornering curvature"
        )
        check(
            float(service.curvature) > float(baseline_service.curvature) * 1.03,
            label + ": braking did not improve the traveled cornering curvature"
        )
        check(
            float(light_coast.curvature) > float(baseline_light_coast.curvature) * 1.03,
            label + ": light lift-off steering did not improve traveled curvature"
        )
        check(
            float(light_service.curvature) > float(baseline_light_service.curvature) * 1.02,
            label + ": light braking steering did not improve traveled curvature"
        )
        check(float(light_coast.max_drift) < 15.0, label + ": light lift-off cornering lacked slip headroom")
        check(float(light_coast.max_yaw) < 1.20, label + ": light lift-off cornering lacked yaw headroom")
        check(float(light_service.max_drift) < 15.0, label + ": light braking cornering lacked slip headroom")
        check(float(light_service.max_yaw) < 1.20, label + ": light braking cornering lacked yaw headroom")
        check(
            float(coast.max_drift) <= float(baseline_coast.max_drift) + 0.75,
            label + ": lift-off assistance increased slip"
        )
        check(
            float(service.max_drift) <= float(baseline_service.max_drift) + 0.75,
            label + ": braking assistance increased slip"
        )
        print(
            "DECELERATION_AB ", label,
            " coast_decel=", coast_deceleration,
            " brake_decel=", brake_deceleration,
            " coast_heading_before=", baseline_coast.heading,
            " coast_heading_after=", coast.heading,
            " coast_curvature_before=", baseline_coast.curvature,
            " coast_curvature_after=", coast.curvature,
            " brake_heading_before=", baseline_service.heading,
            " brake_heading_after=", service.heading,
            " brake_curvature_before=", baseline_service.curvature,
            " brake_curvature_after=", service.curvature
        )

        print(
            "LIGHT_CORNER_AB ", label,
            " coast_drift=", light_coast.max_drift,
            " coast_yaw=", light_coast.max_yaw,
            " coast_curvature_before=", baseline_light_coast.curvature,
            " coast_curvature_after=", light_coast.curvature,
            " brake_drift=", light_service.max_drift,
            " brake_yaw=", light_service.max_yaw,
            " brake_curvature_before=", baseline_light_service.curvature,
            " brake_curvature_after=", light_service.curvature
        )

        var power_label: String = label + " full throttle"
        check(normal.final_position.distance_to(baseline_normal.final_position) < 0.001, power_label + ": changed trajectory")
        check(normal.final_velocity.distance_to(baseline_normal.final_velocity) < 0.001, power_label + ": changed velocity")
        check(absf(float(normal.heading) - float(baseline_normal.heading)) < 0.001, power_label + ": changed heading")
        var combined_label: String = label + " accelerate+brake"
        check(coast.final_position.distance_to(combined.final_position) < 0.001, combined_label + ": changed the trajectory versus coasting")
        check(coast.final_velocity.distance_to(combined.final_velocity) < 0.001, combined_label + ": changed velocity versus coasting")
        check(absf(float(coast.heading) - float(combined.heading)) < 0.001, combined_label + ": changed heading versus coasting")
        await check_assist_transition()
        world.queue_free()
        await process_frame
    release_inputs()
    print("BRAKING_FAILURES ", failures.size())
    quit(0 if failures.is_empty() else 1)
