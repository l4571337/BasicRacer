extends SceneTree

var failures: Array[String] = []
var game: Node3D
var speed_scale: float = 1.0
var recovery_enabled: bool = true
var telemetry_file: FileAccess
var current_label: String = ""
var maximum_horizontal_speed: float = 0.0
var maximum_velocity_length: float = 0.0
var maximum_distance: float = 0.0
var maximum_yaw: float = 0.0
var maximum_slip: float = 0.0
var airborne_frames: int = 0
var collision_frames: int = 0
var hard_contact_frames: int = 0
var anomaly_prints: int = 0
var record_samples: bool = true
var service_brake_violations: int = 0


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


func vector_array(value: Vector3) -> Array:
    return [value.x, value.y, value.z]


func begin_label(label: String) -> void:
    current_label = label
    maximum_horizontal_speed = 0.0
    maximum_velocity_length = 0.0
    maximum_distance = 0.0
    maximum_yaw = 0.0
    maximum_slip = 0.0
    airborne_frames = 0
    collision_frames = 0
    hard_contact_frames = 0
    service_brake_violations = 0
    anomaly_prints = 0
    print("TELEMETRY_BEGIN ", current_label)


func record_telemetry(frame: int, telemetry: Dictionary) -> void:
    var car: RacerCar = game.car
    var track: RaceTrack = game.track
    var horizontal_speed: float = Vector2(car.velocity.x, car.velocity.z).length()
    var velocity_length: float = car.velocity.length()
    var distance: float = float(telemetry.distance)
    var collisions: Array = []
    var hard_contact: bool = false
    for hit_index in range(car.get_slide_collision_count()):
        var hit: KinematicCollision3D = car.get_slide_collision(hit_index)
        var collider: Node = hit.get_collider() as Node
        var normal: Vector3 = hit.get_normal()
        collisions.append({
            "name": collider.name if collider != null else "unknown",
            "normal": vector_array(normal),
            "travel": vector_array(hit.get_travel()),
            "position": vector_array(hit.get_position()),
        })
        if normal.y < 0.55 and horizontal_speed > 4.0:
            hard_contact = true
    var sample: Dictionary = {
        "type": "sample",
        "label": current_label,
        "frame": frame,
        "position": vector_array(car.global_position),
        "velocity": vector_array(car.velocity),
        "forward": vector_array(-car.global_transform.basis.z),
        "speed": car.speed,
        "horizontal_speed": horizontal_speed,
        "velocity_length": velocity_length,
        "progress": float(telemetry.progress),
        "distance": distance,
        "target_speed": float(telemetry.target_speed),
        "steering_command": float(telemetry.steering),
        "steering": car._steering,
        "throttle": Input.get_axis(&"brake", &"accelerate"),
        "brake_pressed": Input.is_action_pressed(&"brake"),
        "slide_pressed": Input.is_action_pressed(&"slide"),
        "handbrake": car._handbrake,
        "grounded": car._grounded,
        "on_floor": car.is_on_floor(),
        "air_time": car.get_air_time(),
        "floor_normal": vector_array(car.get_floor_normal()),
        "surface": car._surface_kind,
        "yaw_rate": car.get_yaw_rate(),
        "lateral_speed": car._lateral_speed,
        "slip_angle": car.get_drift_angle(),
        "longitudinal_acceleration": car._longitudinal_acceleration,
        "lateral_acceleration": car._lateral_acceleration,
        "collisions": collisions,
    }
    if Input.is_action_pressed(&"brake") and not Input.is_action_pressed(&"accelerate") \
        and not Input.is_action_pressed(&"slide") and car._handbrake:
        service_brake_violations += 1
    if record_samples:
        telemetry_file.store_line(JSON.stringify(sample))
    maximum_horizontal_speed = maxf(maximum_horizontal_speed, horizontal_speed)
    maximum_velocity_length = maxf(maximum_velocity_length, velocity_length)
    maximum_distance = maxf(maximum_distance, distance)
    maximum_yaw = maxf(maximum_yaw, absf(car.get_yaw_rate()))
    maximum_slip = maxf(maximum_slip, car.get_drift_angle())
    if not car._grounded:
        airborne_frames += 1
    if not collisions.is_empty():
        collision_frames += 1
    if hard_contact:
        hard_contact_frames += 1
    var speed_anomaly: bool = horizontal_speed > car.max_speed * 1.10 + 0.5
    var distance_anomaly: bool = distance > track.track_width * 0.5 + 2.0
    if (speed_anomaly or distance_anomaly or hard_contact) and anomaly_prints < 24:
        anomaly_prints += 1
        print("TELEMETRY_ANOMALY ", JSON.stringify(sample))


func finish_label(completed: bool, lap_time: float, recoveries: int) -> void:
    var summary: Dictionary = {
        "type": "summary",
        "label": current_label,
        "completed": completed,
        "lap_time": lap_time,
        "recoveries": recoveries,
        "max_horizontal_speed": maximum_horizontal_speed,
        "max_velocity_length": maximum_velocity_length,
        "max_distance": maximum_distance,
        "max_yaw": maximum_yaw,
        "max_slip": maximum_slip,
        "airborne_frames": airborne_frames,
        "collision_frames": collision_frames,
        "hard_contact_frames": hard_contact_frames,
    }
    telemetry_file.store_line(JSON.stringify(summary))
    print("TELEMETRY_SUMMARY ", JSON.stringify(summary))


func drive_car(track_length: float) -> Dictionary:
    var car: RacerCar = game.car
    var track: RaceTrack = game.track
    var info: Dictionary = track.get_track_info(car.global_position)
    var progress: float = float(info.progress)
    var speed: float = absf(car.speed)
    var lookahead: float = 8.0 + speed * 0.38
    var target_progress: float = fposmod(progress + lookahead / track_length, 1.0)
    var target: Vector3 = track.center_at(target_progress)
    var local_target: Vector3 = car.global_transform.affine_inverse() * target
    var target_distance_squared: float = maxf(local_target.x * local_target.x + local_target.z * local_target.z, 0.25)
    var desired_steer_angle: float = atan2(2.0 * car.wheelbase * local_target.x, target_distance_squared)
    var steering: float = clampf(
        desired_steer_angle * (1.0 + speed * 0.035) / car.max_steer_angle, -1.0, 1.0
    )
    set_steering(steering)

    var tangent: Vector3 = track.tangent_at(progress)
    tangent.y = 0.0
    tangent = tangent.normalized()
    var curve_distance: float = 12.0 + speed * 1.20
    var curve_angle: float = 0.0
    for step in range(1, 9):
        var curve_progress: float = fposmod(progress + curve_distance * float(step) / 8.0 / track_length, 1.0)
        var ahead: Vector3 = track.tangent_at(curve_progress)
        ahead.y = 0.0
        ahead = ahead.normalized()
        curve_angle = maxf(curve_angle, acos(clampf(tangent.dot(ahead), -1.0, 1.0)))
    var speed_factor: float = clampf(1.08 - curve_angle * 1.55, 0.30, 1.0)
    var target_speed: float = car.max_speed * speed_factor * speed_scale
    if absf(steering) > 0.85:
        target_speed = minf(target_speed, car.max_speed * 0.30)
    elif absf(steering) > 0.55:
        target_speed = minf(target_speed, car.max_speed * 0.50)
    if float(info.distance) > track.track_width * 0.35:
        target_speed = minf(target_speed, 8.0)
    if game.current_track_type == RaceTrack.TrackType.RALLY:
        target_speed = minf(target_speed, car.max_speed * 0.92)

    Input.action_release(&"accelerate")
    Input.action_release(&"brake")
    if car.speed > target_speed + 1.25:
        Input.action_press(&"brake")
    elif car.speed < target_speed - 0.35:
        Input.action_press(&"accelerate")

    return {
        "progress": progress,
        "distance": float(info.distance),
        "target_speed": target_speed,
        "steering": steering,
        "curve": curve_angle,
    }


func drive_lap(track_type: int, car_style: int) -> bool:
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    game.menu._select_car(car_style)
    speed_scale = 0.85 if car_style == RacerCar.CarStyle.BAIXIO else 1.0
    recovery_enabled = car_style != RacerCar.CarStyle.BAIXIO
    if OS.get_environment("RECOVERY") == "0":
        recovery_enabled = false
    game.car.set_avatar(PlayerAvatar.Type.FEMALE)
    game.start_race(track_type)
    begin_label(CarCatalog.get_car_name(car_style) + " / " + RaceTrack.get_track_name(track_type))
    var track_length: float = game.track.get_length()
    var starting_lap: int = game.lap
    var stuck_frames: int = 0
    var recovery_frames: int = 0
    var recovery_steering: float = 0.0
    var recovery_count: int = 0
    var telemetry: Dictionary = {}

    for frame in range(10800):
        telemetry = drive_car(track_length)
        if recovery_frames > 0:
            recovery_frames -= 1
            Input.action_release(&"accelerate")
            Input.action_press(&"brake")
            set_steering(recovery_steering)
        await physics_frame
        record_telemetry(frame, telemetry)
        var horizontal_speed: float = Vector2(game.car.velocity.x, game.car.velocity.z).length()
        if recovery_frames > 0:
            stuck_frames = 0
        elif frame > 180 and absf(game.car.speed) < 1.2 and horizontal_speed < 1.5:
            stuck_frames += 1
        else:
            stuck_frames = 0
        if stuck_frames >= 45 and recovery_enabled:
            recovery_frames = 75
            recovery_steering = -float(telemetry.steering)
            recovery_count += 1
            stuck_frames = 0
            print("RECOVERY ", current_label, " frame=", frame, " progress=", telemetry.progress)
        if game.lap > starting_lap:
            release_inputs()
            var lap_time: float = game.last_lap_time
            var times: Array = game.best_times.get_times(track_type)
            var records_ok: bool = times.size() == 1 and is_equal_approx(float(times[0]), lap_time)
            var okay: bool = records_ok
            if not records_ok:
                failures.append(current_label + " did not record exactly one transient lap")
            var containment_limit: float = game.track.track_width * 0.5 + 0.75
            if maximum_distance > containment_limit:
                okay = false
                failures.append(current_label + " exceeded containment offset " + str(maximum_distance))
            if hard_contact_frames > 0:
                okay = false
                failures.append(current_label + " had hard contact frames " + str(hard_contact_frames))
            if recovery_count > 0:
                okay = false
                failures.append(current_label + " required recoveries " + str(recovery_count))
            if service_brake_violations > 0:
                okay = false
                failures.append(current_label + " service brake activated slide " + str(service_brake_violations))
            var speed_limit: float = game.car.max_speed * 1.10 + 0.5
            if maximum_horizontal_speed > speed_limit:
                okay = false
                failures.append(current_label + " exceeded speed envelope " + str(maximum_horizontal_speed))
            finish_label(true, lap_time, recovery_count)
            return okay
        if stuck_frames >= 300:
            break

    release_inputs()
    var message: String = "%s LAP_FAILED progress=%f distance=%f speed=%f target=%f steering=%f stuck=%d pos=%s" % [
        current_label, float(telemetry.get("progress", -1.0)), float(telemetry.get("distance", -1.0)),
        game.car.speed, float(telemetry.get("target_speed", -1.0)), float(telemetry.get("steering", 0.0)),
        stuck_frames, str(game.car.global_position),
    ]
    failures.append(message)
    printerr(message)
    finish_label(false, -1.0, recovery_count)
    return false


func _run() -> void:
    record_samples = OS.get_environment("SAMPLES") != "0"
    var output_path: String = OS.get_environment("TELEMETRY_OUT")
    if output_path.is_empty():
        output_path = "user://driving-track-telemetry.jsonl"
    telemetry_file = FileAccess.open(output_path, FileAccess.WRITE)
    if telemetry_file == null:
        printerr("Cannot open telemetry output: ", output_path)
        quit(2)
        return
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    release_inputs()
    var plan: Array = [
        [RacerCar.CarStyle.PITANGA, RaceTrack.TrackType.ALPINE],
        [RacerCar.CarStyle.PITANGA, RaceTrack.TrackType.CANYON],
        [RacerCar.CarStyle.PITANGA, RaceTrack.TrackType.RALLY],
        [RacerCar.CarStyle.FACHO, RaceTrack.TrackType.ALPINE],
    ]
    if OS.get_environment("LAP_SET") == "full":
        plan.clear()
        for style in [RacerCar.CarStyle.PITANGA, RacerCar.CarStyle.FACHO, RacerCar.CarStyle.SERRANO, RacerCar.CarStyle.BAIXIO]:
            for track_type in range(RaceTrack.TRACK_COUNT):
                plan.append([style, track_type])
    var okay: bool = true
    for entry in plan:
        okay = await drive_lap(int(entry[1]), int(entry[0]))
        game.show_track_menu()
        await process_frame
        if not okay:
            break
    release_inputs()
    print("TRACK_TELEMETRY_FAILURES ", failures.size())
    telemetry_file.close()
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
