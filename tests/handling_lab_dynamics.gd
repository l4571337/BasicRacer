extends SceneTree

var game: Node3D
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("CHECK_FAILED ", message)


func wait_physics(count: int) -> void:
    for index in range(count):
        await physics_frame


func prepare_car(point: Vector3) -> void:
    game.car.reset_to(Transform3D(Basis.IDENTITY, point))
    game.car.velocity = Vector3(0.0, 0.0, -14.0)
    game.car.speed = 14.0
    game.car._grounded = true
    await wait_physics(4)


func _run() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    game.best_times = BestTimes.new("", false)
    game.menu.best_times = game.best_times
    await process_frame
    game.start_race(RaceTrack.TrackType.HANDLING)
    await wait_physics(5)
    var results: Dictionary = {}
    for kind in ["asphalt", "ice"]:
        var point: Vector3 = Vector3(0.0 if kind == "asphalt" else 92.0, 0.16, 54.0)
        await prepare_car(point)
        var before: float = game.car.speed
        Input.action_press(&"brake")
        await wait_physics(24)
        Input.action_release(&"brake")
        var after: float = game.car.speed
        print("BRAKING ", kind, " before=", before, " after=", after, " mu=", game.car._surface_mu)
        results[kind] = {"before": before, "after": after}
        check(game.car.get_surface_kind() == kind, "Braking test left " + kind)

        await prepare_car(point)
        var coast_before: float = game.car.speed
        await wait_physics(24)
        var coast_after: float = game.car.speed
        print("COASTING ", kind, " before=", coast_before, " after=", coast_after, " mu=", game.car._surface_mu)
        results[kind]["coast_before"] = coast_before
        results[kind]["coast_after"] = coast_after
        check(game.car.get_surface_kind() == kind, "Coasting test left " + kind)
        var brake_drop: float = before - after
        var coast_drop: float = coast_before - coast_after
        check(coast_drop > 0.2, kind + ": lift-off did not slow the car")
        check(coast_after > after, kind + ": lift-off slowed more than the service brake")
        check(coast_drop < brake_drop * 0.45, kind + ": lift-off deceleration is too close to braking")

        await prepare_car(point)
        Input.action_press(&"accelerate")
        Input.action_press(&"steer_left")
        var max_drift: float = 0.0
        var max_yaw: float = 0.0
        for index in range(36):
            await physics_frame
            max_drift = maxf(max_drift, game.car.get_drift_angle())
            max_yaw = maxf(max_yaw, absf(game.car.get_yaw_rate()))
        Input.action_release(&"accelerate")
        Input.action_release(&"steer_left")
        print("CORNERING ", kind, " max_drift=", max_drift, " max_yaw=", max_yaw, " mu=", game.car._surface_mu, " pos=", game.car.global_position)
        results[kind]["drift"] = max_drift
        results[kind]["yaw"] = max_yaw
        check(game.car.get_surface_kind() == kind, "Cornering test left " + kind)
    check(float(results["asphalt"]["after"]) < float(results["asphalt"]["before"]), "Asphalt braking did not slow the car")
    check(float(results["ice"]["after"]) > float(results["asphalt"]["after"]), "Ice braking is not longer than asphalt braking")
    print("HANDLING_LAB_DYNAMICS_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
