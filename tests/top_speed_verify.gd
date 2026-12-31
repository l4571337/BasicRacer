extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("CHECK_FAILED ", message)


func physics_frames(count: int) -> void:
    for frame in range(count):
        await physics_frame


func measure(style: int) -> float:
    var world: Node3D = Node3D.new()
    root.add_child(world)
    var ground: StaticBody3D = StaticBody3D.new()
    var collision: CollisionShape3D = CollisionShape3D.new()
    var shape: BoxShape3D = BoxShape3D.new()
    shape.size = Vector3(2000.0, 0.2, 2000.0)
    collision.shape = shape
    collision.position = Vector3(0.0, -1.1, 0.0)
    ground.add_child(collision)
    world.add_child(ground)
    var car: RacerCar = RacerCar.new()
    car.car_style = style
    world.add_child(car)
    car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.92, 0.0)))
    await physics_frames(30)
    Input.action_press(&"accelerate")
    await physics_frames(840)
    var before: float = car.speed
    await physics_frames(60)
    var final_speed: float = car.speed
    Input.action_release(&"accelerate")
    var label: String = CarCatalog.get_car_name(style)
    print("TOP_SPEED ", label, " limiter_kmh=", car.max_speed * 3.6,
        " actual_kmh=", final_speed * 3.6, " last_second_delta=", final_speed - before,
        " position=", car.global_position)
    check(final_speed > car.max_speed * 0.70, label + " did not approach its speed limiter")
    check(final_speed <= car.max_speed + 0.05, label + " exceeded its speed limiter")
    check(absf(final_speed - before) < 0.50, label + " top speed had not stabilized")
    world.queue_free()
    await process_frame
    return final_speed


func _run() -> void:
    for action in [&"accelerate", &"brake", &"slide", &"steer_left", &"steer_right"]:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
    var speeds: Array[float] = []
    for style in [RacerCar.CarStyle.PITANGA, RacerCar.CarStyle.FACHO, RacerCar.CarStyle.SERRANO, RacerCar.CarStyle.BAIXIO]:
        speeds.append(await measure(style))
    for index in range(speeds.size()):
        for other in range(index + 1, speeds.size()):
            check(absf(speeds[index] - speeds[other]) > 0.25, "Top speeds are not distinct between " + str(index) + " and " + str(other))
    print("TOP_SPEED_FAILURES ", failures.size())
    quit(0 if failures.is_empty() else 1)
