extends SceneTree

var world: Node3D
var car: RacerCar
var failures: Array[String] = []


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


func reset_car() -> void:
    release_inputs()
    car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.92, 0.0)))
    await physics_frames(30)


func prepare_corner() -> void:
    Input.action_press(&"accelerate")
    await physics_frames(120)
    Input.action_press(&"steer_right")
    await physics_frames(30)


func measure(mode: String, frames: int) -> Dictionary:
    var start_forward: Vector3 = -car.global_transform.basis.z
    var start_speed: float = car.speed
    var maximum_drift: float = 0.0
    var maximum_yaw: float = 0.0
    var maximum_roll: float = 0.0
    var airborne: bool = false
    for frame in range(frames):
        await physics_frame
        maximum_drift = maxf(maximum_drift, car.get_drift_angle())
        maximum_yaw = maxf(maximum_yaw, absf(car.get_yaw_rate()))
        maximum_roll = maxf(maximum_roll, absf(car._body_visuals.rotation.z))
        if not car._grounded:
            airborne = true
    var end_forward: Vector3 = -car.global_transform.basis.z
    var heading: float = rad_to_deg(start_forward.signed_angle_to(end_forward, Vector3.UP))
    return {
        "mode": mode,
        "start_speed": start_speed,
        "max_drift": maximum_drift,
        "max_yaw": maximum_yaw,
        "heading": heading,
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
        " max_roll=", result.max_roll,
        " airborne=", result.airborne,
        " final_drift=", result.final_drift
    )
    var label: String = CarCatalog.get_car_name(style) + " " + mode
    check(not bool(result.airborne), label + ": braking or cornering became airborne")
    check(float(result.max_roll) <= 0.08, label + ": body roll exceeded the normal limit")
    if mode == "straight":
        check(float(result.speed) < float(result.start_speed) - 1.0, label + ": service brake did not slow the car")
        check(float(result.max_drift) < 1.0, label + ": straight braking produced slip")
        return
    check(float(result.max_drift) <= 18.5, label + ": normal slip limit exceeded")
    check(float(result.max_yaw) <= 1.45, label + ": normal yaw limit exceeded")
    if mode == "service_corner":
        check(float(result.speed) < float(result.start_speed) - 0.5, label + ": corner braking did not slow the car")
        check(float(result.speed) > 0.0, label + ": short corner braking unexpectedly reached reverse")


func run_mode(style: int, mode: String) -> Dictionary:
    await reset_car()
    var frames: int = 45
    if mode == "straight":
        Input.action_press(&"accelerate")
        await physics_frames(120)
        Input.action_release(&"accelerate")
        Input.action_press(&"brake")
    else:
        await prepare_corner()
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


func _run() -> void:
    check(not InputMap.has_action(&"slide"), "Removed Slide input action still exists")
    for action in [&"accelerate", &"brake", &"steer_left", &"steer_right"]:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
    for style in [RacerCar.CarStyle.PITANGA, RacerCar.CarStyle.FACHO, RacerCar.CarStyle.SERRANO, RacerCar.CarStyle.BAIXIO]:
        await create_car(style)
        await run_mode(style, "straight")
        await run_mode(style, "normal")
        await run_mode(style, "service_corner")
        var coast: Dictionary = await run_mode(style, "coast_corner")
        var combined: Dictionary = await run_mode(style, "combined")
        var label: String = CarCatalog.get_car_name(style) + " accelerate+brake"
        check(coast.final_position.distance_to(combined.final_position) < 0.001, label + ": changed the trajectory versus coasting")
        check(coast.final_velocity.distance_to(combined.final_velocity) < 0.001, label + ": changed velocity versus coasting")
        check(absf(float(coast.heading) - float(combined.heading)) < 0.001, label + ": changed heading versus coasting")
        world.queue_free()
        await process_frame
    release_inputs()
    print("BRAKING_FAILURES ", failures.size())
    quit(0 if failures.is_empty() else 1)
