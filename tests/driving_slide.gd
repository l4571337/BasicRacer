extends SceneTree

var world: Node3D
var car: RacerCar
var failures: Array[String] = []


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("SLIDE_CHECK_FAILED ", message)


func _initialize() -> void:
    call_deferred("_run")


func release_inputs() -> void:
    for action in [&"accelerate", &"brake", &"slide", &"steer_left", &"steer_right"]:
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
    var maximum_drift: float = 0.0
    var maximum_yaw: float = 0.0
    var maximum_roll: float = 0.0
    var maximum_late_roll: float = 0.0
    var handbrake_frames: int = 0
    var airborne: bool = false
    for frame in range(frames):
        await physics_frame
        maximum_drift = maxf(maximum_drift, car.get_drift_angle())
        maximum_yaw = maxf(maximum_yaw, absf(car.get_yaw_rate()))
        maximum_roll = maxf(maximum_roll, absf(car._body_visuals.rotation.z))
        if frame >= 15:
            maximum_late_roll = maxf(maximum_late_roll, absf(car._body_visuals.rotation.z))
        if car._handbrake:
            handbrake_frames += 1
        if not car._grounded:
            airborne = true
    var end_forward: Vector3 = -car.global_transform.basis.z
    var heading: float = rad_to_deg(start_forward.signed_angle_to(end_forward, Vector3.UP))
    return {
        "mode": mode,
        "max_drift": maximum_drift,
        "max_yaw": maximum_yaw,
        "heading": heading,
        "max_roll": maximum_roll,
        "late_roll": maximum_late_roll,
        "final_roll": absf(car._body_visuals.rotation.z),
        "handbrake_frames": handbrake_frames,
        "airborne": airborne,
        "final_drift": car.get_drift_angle(),
        "speed": car.speed,
    }


func print_result(style: int, result: Dictionary, recovery_drift: float = -1.0) -> void:
    print(
        "SLIDE_TELEMETRY ", CarCatalog.get_car_name(style), " ", result.mode,
        " max_drift=", result.max_drift,
        " max_yaw=", result.max_yaw,
        " heading=", result.heading,
        " max_roll=", result.max_roll,
        " late_roll=", result.late_roll,
        " final_roll=", result.final_roll,
        " handbrake_frames=", result.handbrake_frames,
        " airborne=", result.airborne,
        " final_drift=", result.final_drift,
        " recovery_drift=", recovery_drift,
        " speed=", result.speed
    )
    var label: String = CarCatalog.get_car_name(style) + " " + str(result.mode)
    if result.mode == "straight":
        check(int(result.handbrake_frames) == 0, label + ": straight braking activated a slide")
        check(float(result.max_drift) < 1.0, label + ": straight braking produced slip")
    elif result.mode in ["normal", "service_corner"]:
        check(int(result.handbrake_frames) == 0, label + ": service cornering activated a slide")
        check(float(result.max_drift) <= 18.5, label + ": normal slip limit exceeded")
        check(float(result.max_yaw) <= 1.45, label + ": normal yaw limit exceeded")
        check(not bool(result.airborne), label + ": normal cornering became airborne")
        if result.mode == "service_corner":
            check(float(result.speed) > 0.0, label + ": service braking unexpectedly reached reverse")
    elif result.mode in ["slide_only", "combined", "legacy_combined"]:
        check(int(result.handbrake_frames) == 90, label + ": slide did not remain active")
        check(float(result.max_drift) > 2.0 and float(result.max_drift) <= 10.5, label + ": slide angle outside target")
        check(float(result.max_yaw) <= 0.80, label + ": slide yaw too high")
        check(absf(float(result.heading)) < 90.0, label + ": slide caused a spin")
        check(float(result.late_roll) <= 0.045 and float(result.final_roll) <= 0.036, label + ": slide roll too high")
        check(not bool(result.airborne), label + ": slide became airborne")
        check(float(result.final_drift) <= 10.5, label + ": final slide angle too high")
        check(float(result.speed) > 5.0, label + ": slide lost too much momentum")
        check(recovery_drift >= 0.0 and recovery_drift < 5.0, label + ": slide did not recover")


func run_mode(style: int, mode: String) -> void:
    await reset_car()
    if mode == "straight":
        Input.action_press(&"accelerate")
        await physics_frames(120)
        Input.action_release(&"accelerate")
        Input.action_press(&"brake")
        var straight: Dictionary = await measure(mode, 45)
        print_result(style, straight)
        release_inputs()
        return

    await prepare_corner()
    if mode in ["slide_only", "service_corner"]:
        Input.action_release(&"accelerate")
    if mode in ["slide_only", "combined"]:
        Input.action_press(&"slide")
    elif mode in ["service_corner", "legacy_combined"]:
        Input.action_press(&"brake")
    var slide_frames: int = 90 if mode in ["slide_only", "combined", "legacy_combined"] else 45
    if mode == "service_corner":
        slide_frames = 30
    var result: Dictionary = await measure(mode, slide_frames)
    release_inputs()
    var recovery: Dictionary = await measure("recovery", 60)
    print_result(style, result, recovery.final_drift)


func _run() -> void:
    for action in [&"accelerate", &"brake", &"slide", &"steer_left", &"steer_right"]:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
    for style in [RacerCar.CarStyle.PITANGA, RacerCar.CarStyle.FACHO, RacerCar.CarStyle.SERRANO, RacerCar.CarStyle.BAIXIO]:
        await create_car(style)
        for mode in ["straight", "normal", "service_corner", "slide_only", "combined", "legacy_combined"]:
            await run_mode(style, mode)
        world.queue_free()
        await process_frame
    release_inputs()
    print("SLIDE_FAILURES ", failures.size())
    quit(0 if failures.is_empty() else 1)
