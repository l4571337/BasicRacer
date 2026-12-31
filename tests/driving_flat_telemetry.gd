extends SceneTree

var world: Node3D
var car: RacerCar
var telemetry_file: FileAccess
var current_car_name: String = ""
var current_scenario: String = ""
var current_phase: String = ""
var stats: Dictionary = {}
var previous_yaw: float = 0.0
var previous_lateral_acceleration: float = 0.0
var record_samples: bool = true
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func release_inputs() -> void:
    for action in [&"accelerate", &"brake", &"slide", &"steer_left", &"steer_right"]:
        Input.action_release(action)


func set_steering(steering: float) -> void:
    Input.action_release(&"steer_left")
    Input.action_release(&"steer_right")
    if steering > 0.01:
        Input.action_press(&"steer_right", minf(steering, 1.0))
    elif steering < -0.01:
        Input.action_press(&"steer_left", minf(-steering, 1.0))


func physics_frames(count: int) -> void:
    for index in range(count):
        await physics_frame


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("FLAT_CHECK_FAILED ", message)


func apply_handling_overrides() -> void:
    var text: String = OS.get_environment("HANDLING_OVERRIDES")
    if text.is_empty():
        return
    var parsed: Variant = JSON.parse_string(text)
    if not parsed is Dictionary:
        failures.append("HANDLING_OVERRIDES must be a JSON object")
        printerr("FLAT_CHECK_FAILED HANDLING_OVERRIDES must be a JSON object")
        return
    var properties: Array[StringName] = []
    for property in car.get_property_list():
        properties.append(StringName(property.name))
    for key in parsed:
        var property_name: StringName = StringName(str(key))
        if not properties.has(property_name):
            failures.append("Unknown handling override: " + str(key))
            printerr("FLAT_CHECK_FAILED Unknown handling override: ", key)
            continue
        car.set(property_name, parsed[key])
    print("HANDLING_OVERRIDES ", JSON.stringify(parsed))


func vector_array(value: Vector3) -> Array:
    return [value.x, value.y, value.z]


func create_car(style: int) -> void:
    release_inputs()
    world = Node3D.new()
    root.add_child(world)
    var ground: StaticBody3D = StaticBody3D.new()
    var collision: CollisionShape3D = CollisionShape3D.new()
    var shape: BoxShape3D = BoxShape3D.new()
    shape.size = Vector3(3000.0, 0.2, 3000.0)
    collision.shape = shape
    collision.position = Vector3(0.0, -1.1, 0.0)
    ground.add_child(collision)
    world.add_child(ground)
    car = RacerCar.new()
    car.car_style = style
    world.add_child(car)
    apply_handling_overrides()
    current_car_name = CarCatalog.get_car_name(style)
    car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.92, 0.0)))
    await physics_frames(30)


func reset_car() -> void:
    release_inputs()
    car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.92, 0.0)))
    await physics_frames(30)


func begin_scenario(scenario: String) -> void:
    current_scenario = scenario
    current_phase = scenario
    previous_yaw = car.get_yaw_rate()
    previous_lateral_acceleration = car._lateral_acceleration
    var horizontal_speed: float = Vector2(car.velocity.x, car.velocity.z).length()
    stats = {
        "type": "summary",
        "car": current_car_name,
        "scenario": scenario,
        "start_position": vector_array(car.global_position),
        "initial_speed": horizontal_speed,
        "frames": 0,
        "max_horizontal_speed": horizontal_speed,
        "max_velocity_length": car.velocity.length(),
        "max_slip": 0.0,
        "max_yaw": 0.0,
        "max_abs_lateral_acceleration": 0.0,
        "max_yaw_jerk": 0.0,
        "max_lateral_jerk": 0.0,
        "max_abs_x": 0.0,
        "max_roll": 0.0,
        "airborne_frames": 0,
        "hard_contact_frames": 0,
        "handbrake_frames": 0,
        "first_100_kmh_frame": -1,
        "phase_max_slip": {},
        "phase_max_yaw": {},
    }
    print("FLAT_BEGIN ", current_car_name, " / ", scenario, " initial_speed=", horizontal_speed)


func record_telemetry(frame: int) -> void:
    var horizontal_speed: float = Vector2(car.velocity.x, car.velocity.z).length()
    var yaw: float = car.get_yaw_rate()
    var raw_slip: float = car.get_drift_angle()
    var slip: float = raw_slip if horizontal_speed >= 2.0 and car.speed > 0.5 else 0.0
    var yaw_jerk: float = absf(yaw - previous_yaw) * 60.0
    var lateral_jerk: float = absf(car._lateral_acceleration - previous_lateral_acceleration) * 60.0
    previous_yaw = yaw
    previous_lateral_acceleration = car._lateral_acceleration
    var collisions: Array = []
    var hard_contact: bool = false
    for hit_index in range(car.get_slide_collision_count()):
        var hit: KinematicCollision3D = car.get_slide_collision(hit_index)
        var collider: Node = hit.get_collider() as Node
        var normal: Vector3 = hit.get_normal()
        collisions.append({
            "name": collider.name if collider != null else "unknown",
            "normal": vector_array(normal),
        })
        if normal.y < 0.55 and horizontal_speed > 4.0:
            hard_contact = true
    stats["frames"] = int(stats["frames"]) + 1
    if car._handbrake:
        stats["handbrake_frames"] = int(stats["handbrake_frames"]) + 1
    stats["max_horizontal_speed"] = maxf(float(stats["max_horizontal_speed"]), horizontal_speed)
    stats["max_velocity_length"] = maxf(float(stats["max_velocity_length"]), car.velocity.length())
    stats["max_slip"] = maxf(float(stats["max_slip"]), slip)
    stats["max_yaw"] = maxf(float(stats["max_yaw"]), absf(yaw))
    stats["max_abs_lateral_acceleration"] = maxf(float(stats["max_abs_lateral_acceleration"]), absf(car._lateral_acceleration))
    stats["max_yaw_jerk"] = maxf(float(stats["max_yaw_jerk"]), yaw_jerk)
    stats["max_lateral_jerk"] = maxf(float(stats["max_lateral_jerk"]), lateral_jerk)
    stats["max_abs_x"] = maxf(float(stats["max_abs_x"]), absf(car.global_position.x))
    stats["max_roll"] = maxf(float(stats["max_roll"]), absf(car._body_visuals.rotation.z))
    if not car._grounded:
        stats["airborne_frames"] = int(stats["airborne_frames"]) + 1
    if hard_contact:
        stats["hard_contact_frames"] = int(stats["hard_contact_frames"]) + 1
    if float(stats["first_100_kmh_frame"]) < 0.0 and horizontal_speed >= 27.7777778:
        stats["first_100_kmh_frame"] = frame
    var phase_slip: Dictionary = stats["phase_max_slip"]
    var phase_yaw: Dictionary = stats["phase_max_yaw"]
    phase_slip[current_phase] = maxf(float(phase_slip.get(current_phase, 0.0)), slip)
    phase_yaw[current_phase] = maxf(float(phase_yaw.get(current_phase, 0.0)), absf(yaw))
    if not record_samples:
        return
    var sample: Dictionary = {
        "type": "sample",
        "car": current_car_name,
        "scenario": current_scenario,
        "phase": current_phase,
        "frame": frame,
        "position": vector_array(car.global_position),
        "velocity": vector_array(car.velocity),
        "forward": vector_array(-car.global_transform.basis.z),
        "speed": car.speed,
        "horizontal_speed": horizontal_speed,
        "steering": car._steering,
        "throttle": Input.get_axis(&"brake", &"accelerate"),
        "handbrake": car._handbrake,
        "grounded": car._grounded,
        "on_floor": car.is_on_floor(),
        "air_time": car.get_air_time(),
        "floor_normal": vector_array(car.get_floor_normal()),
        "yaw_rate": yaw,
        "lateral_speed": car._lateral_speed,
        "slip_angle": raw_slip,
        "measured_slip": slip,
        "longitudinal_acceleration": car._longitudinal_acceleration,
        "lateral_acceleration": car._lateral_acceleration,
        "roll": car._body_visuals.rotation.z,
        "collisions": collisions,
    }
    telemetry_file.store_line(JSON.stringify(sample))


func drive_frames(count: int, phase: String) -> void:
    current_phase = phase
    for frame in range(count):
        await physics_frame
        record_telemetry(frame)


func finish_scenario() -> void:
    release_inputs()
    var horizontal_speed: float = Vector2(car.velocity.x, car.velocity.z).length()
    var start: Vector3 = Vector3.ZERO
    var start_array: Array = stats["start_position"]
    start = Vector3(float(start_array[0]), float(start_array[1]), float(start_array[2]))
    stats["final_speed"] = horizontal_speed
    var raw_final_slip: float = car.get_drift_angle()
    stats["final_slip"] = raw_final_slip if horizontal_speed >= 2.0 and car.speed > 0.5 else 0.0
    stats["final_yaw"] = car.get_yaw_rate()
    stats["final_position"] = vector_array(car.global_position)
    stats["travel_distance"] = start.distance_to(car.global_position)
    stats["duration_seconds"] = float(stats["frames"]) / 60.0
    validate_scenario()
    telemetry_file.store_line(JSON.stringify(stats))
    print("FLAT_SUMMARY ", JSON.stringify(stats))


func validate_scenario() -> void:
    var label: String = current_car_name + " " + current_scenario
    check(int(stats["hard_contact_frames"]) == 0, label + ": hard contact occurred")
    check(int(stats["airborne_frames"]) == 0, label + ": unexpected airborne frame")
    if current_scenario != "slide":
        check(int(stats["handbrake_frames"]) == 0, label + ": unintended handbrake activation")
    match current_scenario:
        "acceleration":
            check(float(stats["final_speed"]) > car.max_speed * 0.70, label + ": acceleration too slow")
            check(float(stats["final_speed"]) <= car.max_speed + 0.05, label + ": speed limiter exceeded")
        "braking":
            check(float(stats["final_speed"]) <= 0.30, label + ": service brake did not stop the car")
            check(float(stats["max_slip"]) < 1.0, label + ": straight braking produced slip")
        "slide":
            var phase_slip: Dictionary = stats["phase_max_slip"]
            var phase_yaw: Dictionary = stats["phase_max_yaw"]
            var slide_slip: float = float(phase_slip.get("slide", 0.0))
            var slide_yaw: float = float(phase_yaw.get("slide", 0.0))
            check(slide_slip > 2.0 and slide_slip <= 10.5, label + ": slide angle outside target")
            check(slide_yaw <= 0.80, label + ": slide yaw too high")
            check(float(stats["final_slip"]) < 5.0, label + ": slide did not recover")
            check(float(stats["final_speed"]) > 5.0, label + ": slide lost too much momentum")
        _:
            if current_scenario.begins_with("corner_") or current_scenario.begins_with("sweep_") or current_scenario.begins_with("step_"):
                check(float(stats["max_slip"]) <= 18.5, label + ": normal slip limit exceeded")
                check(float(stats["max_yaw"]) <= 1.45, label + ": normal yaw limit exceeded")


func accelerate_to(target_speed: float) -> void:
    release_inputs()
    Input.action_press(&"accelerate")
    for frame in range(720):
        await physics_frame
        if Vector2(car.velocity.x, car.velocity.z).length() >= target_speed:
            break
    release_inputs()


func scenario_enabled(scenario: String, selected: PackedStringArray) -> bool:
    return selected.is_empty() or scenario in selected


func run_scenarios(selected: PackedStringArray) -> void:
    if scenario_enabled("acceleration", selected):
        await reset_car()
        begin_scenario("acceleration")
        Input.action_press(&"accelerate")
        await drive_frames(600, "acceleration")
        finish_scenario()

    if scenario_enabled("braking", selected):
        await reset_car()
        await accelerate_to(30.0)
        begin_scenario("braking")
        Input.action_press(&"brake")
        current_phase = "braking"
        for frame in range(180):
            await physics_frame
            record_telemetry(frame)
            if car.speed <= 0.15 and Vector2(car.velocity.x, car.velocity.z).length() < 0.30:
                break
        finish_scenario()

    for target_speed in [20.0, 30.0, 40.0]:
        var scenario: String = "corner_" + str(int(target_speed))
        if not scenario_enabled(scenario, selected):
            continue
        await reset_car()
        await accelerate_to(target_speed)
        begin_scenario(scenario)
        set_steering(0.55)
        await drive_frames(120, "coast_corner")
        finish_scenario()

    if OS.get_environment("SWEEPS") == "1":
        for target_speed in [20.0, 30.0, 40.0]:
            for steering_command in [0.20, 0.35, 0.55]:
                var scenario: String = "sweep_%d_%02d" % [int(target_speed), int(steering_command * 100.0)]
                if not scenario_enabled(scenario, selected):
                    continue
                await reset_car()
                await accelerate_to(target_speed)
                begin_scenario(scenario)
                set_steering(steering_command)
                await drive_frames(120, "coast_corner")
                finish_scenario()

    if scenario_enabled("slide", selected):
        await reset_car()
        await accelerate_to(25.0)
        begin_scenario("slide")
        Input.action_press(&"accelerate")
        set_steering(0.55)
        await drive_frames(30, "corner_entry")
        Input.action_press(&"slide")
        await drive_frames(90, "slide")
        release_inputs()
        await drive_frames(120, "recovery")
        finish_scenario()

    for target_speed in [8.0, 20.0, 35.0]:
        var scenario: String = "step_" + str(int(target_speed))
        if not scenario_enabled(scenario, selected):
            continue
        await reset_car()
        await accelerate_to(target_speed)
        begin_scenario(scenario)
        var commands: Array[float] = [0.20, 0.45, 0.70, 0.45, 0.20, 0.0, -0.20, -0.45]
        for index in range(commands.size()):
            set_steering(commands[index])
            await drive_frames(30, "step_" + str(index))
        finish_scenario()


func _run() -> void:
    for action in [&"accelerate", &"brake", &"slide", &"steer_left", &"steer_right"]:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
    var output_path: String = OS.get_environment("TELEMETRY_OUT")
    if output_path.is_empty():
        output_path = "user://driving-flat-telemetry.jsonl"
    telemetry_file = FileAccess.open(output_path, FileAccess.WRITE)
    if telemetry_file == null:
        printerr("Cannot open telemetry output: ", output_path)
        quit(2)
        return
    record_samples = OS.get_environment("SAMPLES") != "0"
    var selected_text: String = OS.get_environment("SCENARIOS")
    var selected: PackedStringArray = selected_text.split(",", false) if not selected_text.is_empty() else PackedStringArray()
    var styles: Array[int] = []
    var style_text: String = OS.get_environment("STYLE")
    if style_text.is_empty():
        styles = [RacerCar.CarStyle.PITANGA, RacerCar.CarStyle.FACHO, RacerCar.CarStyle.SERRANO, RacerCar.CarStyle.BAIXIO]
    else:
        styles = [int(style_text)]
    for style in styles:
        await create_car(style)
        await run_scenarios(selected)
        world.queue_free()
        await process_frame
    release_inputs()
    telemetry_file.close()
    print("FLAT_TELEMETRY_COMPLETE")
    print("FLAT_FAILURES ", failures.size())
    quit(0 if failures.is_empty() else 1)
