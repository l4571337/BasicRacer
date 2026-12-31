extends SceneTree

var failures: Array[String] = []
var game: Node3D


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("CHECK_FAILED ", message)


func wait_physics(count: int) -> void:
    for index in range(count):
        await physics_frame


func _run() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    await process_frame
    game.start_race(RaceTrack.TrackType.HANDLING)
    await wait_physics(5)
    var points: Dictionary = {
        "asphalt": Vector3(0.0, 0.16, 48.0),
        "dirt": Vector3(-50.0, 0.16, 48.0),
        "grass": Vector3(50.0, 0.16, 48.0),
        "sand": Vector3(-92.0, 0.16, 48.0),
        "ice": Vector3(92.0, 0.16, 48.0),
    }
    for car_index in range(CarCatalog.COUNT):
        var style: int = CarCatalog.style_for_index(car_index)
        game.menu._select_car(style)
        var car_name: String = CarCatalog.get_car_name(style)
        var speeds: Dictionary = {}
        for kind in points:
            game.car.reset_to(Transform3D(Basis.IDENTITY, points[kind]))
            Input.action_press(&"accelerate")
            await wait_physics(60)
            Input.action_release(&"accelerate")
            speeds[kind] = game.car.speed
            print("CAR_SURFACE ", car_name, " ", kind, " speed=", game.car.speed, " mu=", game.car._surface_mu, " pos=", game.car.global_position)
            check(game.car.get_surface_kind() == kind, car_name + " lost surface " + kind)
            check(game.car.speed > 0.5, car_name + " cannot move on " + kind)
            check(game.car.global_position.y > -0.5, car_name + " fell through " + kind)
            check(absf(game.car.global_position.x) < 110.0 and absf(game.car.global_position.z) < 80.0, car_name + " escaped arena on " + kind)
        check(float(speeds["asphalt"]) > float(speeds["sand"]), car_name + " has no asphalt/sand difference")
        check(float(speeds["asphalt"]) > float(speeds["grass"]), car_name + " has no asphalt/grass difference")
    for track_type in range(RaceTrack.TRACK_COUNT):
        check(transient.get_times(track_type).is_empty(), "Car matrix wrote a lap record")
    print("HANDLING_LAB_CAR_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
