extends SceneTree

var failures: Array[String] = []
var game: Node3D


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("CHECK_FAILED ", message)


func release_inputs() -> void:
    for action in [&"accelerate", &"brake", &"slide", &"steer_left", &"steer_right"]:
        Input.action_release(action)


func physics_frames(count: int) -> void:
    for frame in range(count):
        await physics_frame


func _run() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    release_inputs()

    game.car.set_avatar(PlayerAvatar.Type.FEMALE)
    game.start_race(RaceTrack.TrackType.RALLY)
    await physics_frames(30)
    var airborne_spawn: Transform3D = game.track.get_transform_at(0.43)
    airborne_spawn.origin += Vector3.UP * 8.0
    game.car.reset_to(airborne_spawn)
    game.car.velocity = -airborne_spawn.basis.z * 12.0 + Vector3.UP * 2.0
    await physics_frames(12)
    check(game.car.is_airborne(), "Reset test did not begin while airborne")
    check(game.car.get_air_time() > 0.10, "Airborne timer did not advance before reset")
    game.race_time = 12.5
    game.lap = 3
    game.restart_race()
    var start: Transform3D = game.track.get_start_transform()
    check(game.car.global_position.distance_to(start.origin) < 0.001, "Midair reset did not restore the start position")
    check(game.car.velocity.length_squared() < 0.000001, "Midair reset retained linear velocity")
    check(is_zero_approx(game.car.speed), "Midair reset retained scalar speed")
    check(is_zero_approx(game.car._lateral_speed), "Midair reset retained lateral speed")
    check(is_zero_approx(game.car.get_yaw_rate()), "Midair reset retained yaw rate")
    check(is_zero_approx(game.car.get_air_time()), "Midair reset retained air time")
    check(game.lap == 1 and is_zero_approx(game.race_time), "Midair reset did not reset race timing")
    check(not game._checkpoints[0] and not game._checkpoints[1] and not game._checkpoints[2], "Midair reset retained checkpoints")
    await physics_frames(30)
    check(game.car._grounded, "Car did not settle after midair reset")
    print("MIDAIR_RESET_OK air_time_after_reset=", game.car.get_air_time(),
        " position_error=", game.car.global_position.distance_to(start.origin))

    for iteration in range(12):
        var track_type: int = iteration % RaceTrack.TRACK_COUNT
        var car_style: int = CarCatalog.style_for_index(iteration % CarCatalog.COUNT)
        var avatar_type: int = PlayerAvatar.Type.FEMALE if (iteration / 3) % 2 == 0 else PlayerAvatar.Type.FEMALE
        game.show_track_menu()
        game.menu._select_car(car_style)
        game.car.set_avatar(avatar_type)
        game.start_race(track_type)
        await process_frame
        await physics_frame
        check(game.race_active, "Race did not start during switching iteration " + str(iteration))
        check(game.current_track_type == track_type and game.track.track_type == track_type, "Wrong track during switching iteration " + str(iteration))
        check(game.car.track == game.track, "Car track reference stale during iteration " + str(iteration))
        check(game.car.car_style == car_style and game.current_car_style == car_style and game.menu.selected_car_style == car_style, "Wrong car style during iteration " + str(iteration))
        check(game.car.avatar_type == avatar_type, "Wrong avatar during iteration " + str(iteration))
        check(is_instance_valid(game.car._driver), "Driver invalid during iteration " + str(iteration))
        check(game.car._driver.get_parent() == game.car._body_visuals, "Driver detached from sprung mass during iteration " + str(iteration))
        check(game.car._wheel_states.size() == 4 and game.car._suspension_struts.size() == 4, "Suspension incomplete during iteration " + str(iteration))
        game.show_track_menu()
        await process_frame
        check(not game.race_active, "Race remained active after menu iteration " + str(iteration))
        check(not game.car.is_physics_processing(), "Car physics remained active in menu iteration " + str(iteration))
        check(game.menu.visible, "Menu not visible after iteration " + str(iteration))
    print("SWITCHING_OK iterations=12")
    check(transient.get_times(RaceTrack.TrackType.ALPINE).is_empty(), "Unexpected Alpine record in reset/switch test")
    check(transient.get_times(RaceTrack.TrackType.CANYON).is_empty(), "Unexpected Canyon record in reset/switch test")
    check(transient.get_times(RaceTrack.TrackType.RALLY).is_empty(), "Unexpected Rally record in reset/switch test")

    release_inputs()
    print("RESET_SWITCH_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
