extends SceneTree

var failures: Array[String] = []
var game: Node3D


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
    for frame in range(count):
        await physics_frame


func drive_approach(track_length: float, target_speed: float) -> void:
    var car: RacerCar = game.car
    var track: RaceTrack = game.track
    var info: Dictionary = track.get_track_info(car.global_position)
    var progress: float = float(info.progress)
    var speed: float = absf(car.speed)
    var lookahead: float = 8.0 + speed * 0.38
    var target: Vector3 = track.center_at(fposmod(progress + lookahead / track_length, 1.0))
    var local_target: Vector3 = car.global_transform.affine_inverse() * target
    var distance_squared: float = maxf(local_target.x * local_target.x + local_target.z * local_target.z, 0.25)
    var desired_angle: float = atan2(2.0 * car.wheelbase * local_target.x, distance_squared)
    set_steering(clampf(desired_angle * (1.0 + speed * 0.035) / car.max_steer_angle, -1.0, 1.0))

    Input.action_release(&"accelerate")
    Input.action_release(&"brake")
    if car.speed > target_speed + 0.8:
        Input.action_press(&"brake")
    elif car.speed < target_speed - 0.4:
        Input.action_press(&"accelerate")


func run_case(zone_index: int, test_case: Dictionary, car_style: int) -> void:
    var car: RacerCar = game.car
    var track: RaceTrack = game.track
    var track_length: float = track.get_length()
    var zone: Dictionary = track.get_jump_zones()[zone_index]
    var start: float = float(zone.start)
    var lip: float = float(zone.lip)
    var clearance_start: float = float(zone.clearance_start)
    var runout_end: float = float(zone.runout_end)
    var target_speed: float = float(test_case.speed)
    var approach_distance_text: String = OS.get_environment("APPROACH_DISTANCE")
    var approach_distance: float = 18.0 if approach_distance_text.is_empty() else float(approach_distance_text)
    var approach: float = start - approach_distance / track_length
    var spawn: Transform3D = track.get_transform_at(approach)
    spawn.origin += spawn.basis.x * float(test_case.offset)
    spawn.basis = Basis(spawn.basis.y.normalized(), float(test_case.yaw)) * spawn.basis
    release_inputs()
    car.reset_to(spawn)
    await physics_frames(20)

    var forward: Vector3 = -car.global_transform.basis.z
    car.velocity = forward * target_speed
    car.speed = target_speed
    car._lateral_speed = 0.0
    car._yaw_rate = 0.0

    var zone_air_time: float = 0.0
    var maximum_distance: float = 0.0
    var maximum_progress: float = 0.0
    var landed: bool = false
    var was_airborne: bool = false
    var landing_impact: float = 0.0
    var label: String = "%s zone=%d case=%s" % [CarCatalog.get_car_name(car_style), zone_index + 1, str(test_case.label)]

    for frame in range(300):
        drive_approach(track_length, target_speed)
        await physics_frame
        var info: Dictionary = track.get_track_info(car.global_position)
        var progress: float = float(info.progress)
        var airborne: bool = car.is_airborne()
        var in_corridor: bool = progress >= clearance_start and progress <= runout_end
        if in_corridor:
            maximum_distance = maxf(maximum_distance, float(info.distance))
        if progress >= start - 0.002 and progress <= runout_end and airborne:
            zone_air_time = maxf(zone_air_time, car.get_air_time())
        maximum_progress = maxf(maximum_progress, progress)
        if zone_air_time > 0.15 and was_airborne and not airborne and progress > lip:
            landed = true
            landing_impact = car._landing_impact
        was_airborne = airborne
        if landed and progress > minf(runout_end, lip + 25.0 / track_length):
            break

    release_inputs()
    var contained: bool = maximum_distance <= track.track_width * 0.5 + 0.75
    var crossed: bool = maximum_progress >= lip + 0.003
    var okay: bool = zone_air_time > 0.15 and landed and contained and crossed
    print("RAMP_CASE ", label, " air=", zone_air_time, " max_distance=", maximum_distance,
        " max_progress=", maximum_progress, " lip=", lip, " landed=", landed,
        " impact=", landing_impact, " contained=", contained, " ok=", okay)
    if not okay:
        failures.append(label + " failed air/landing/containment/crossing check")


func _run() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    game.car.set_avatar(PlayerAvatar.Type.FEMALE)

    var cases: Array[Dictionary] = [
        {"label": "low", "speed": 18.0, "offset": 0.0, "yaw": 0.0},
        {"label": "high", "speed": 36.0, "offset": 0.0, "yaw": 0.0},
        {"label": "angled", "speed": 26.0, "offset": 1.8, "yaw": deg_to_rad(-7.0)},
    ]
    var styles: Array[int] = [
        RacerCar.CarStyle.PITANGA,
        RacerCar.CarStyle.FACHO,
        RacerCar.CarStyle.SERRANO,
        RacerCar.CarStyle.BAIXIO,
    ]
    for style in styles:
        game.show_track_menu()
        game.menu._select_car(style)
        game.start_race(RaceTrack.TrackType.RALLY)
        await physics_frames(20)
        for zone_index in range(2):
            for test_case in cases:
                await run_case(zone_index, test_case, style)

    release_inputs()
    print("RAMP_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
