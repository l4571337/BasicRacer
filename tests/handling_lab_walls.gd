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


func _run() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    await process_frame
    game.start_race(RaceTrack.TrackType.HANDLING)
    await wait_physics(5)
    var cases: Array[Dictionary] = [
        {"name": "left", "position": Vector3(-107.0, 0.16, 0.0), "velocity": Vector3(-20.0, 0.0, 0.0), "axis": "x", "sign": -1.0},
        {"name": "right", "position": Vector3(107.0, 0.16, 0.0), "velocity": Vector3(20.0, 0.0, 0.0), "axis": "x", "sign": 1.0},
        {"name": "back", "position": Vector3(0.0, 0.16, -77.0), "velocity": Vector3(0.0, 0.0, -20.0), "axis": "z", "sign": -1.0},
        {"name": "front", "position": Vector3(0.0, 0.16, 77.0), "velocity": Vector3(0.0, 0.0, 20.0), "axis": "z", "sign": 1.0},
    ]
    for test_case in cases:
        game.car.reset_to(Transform3D(Basis.IDENTITY, test_case["position"]))
        game.car.velocity = test_case["velocity"]
        game.car.speed = 20.0
        game.car._grounded = true
        await wait_physics(36)
        var position: Vector3 = game.car.global_position
        var coordinate: float = position.x if str(test_case["axis"]) == "x" else position.z
        var limit: float = 110.0 if str(test_case["axis"]) == "x" else 80.0
        print("WALL_IMPACT ", test_case["name"], " pos=", position, " velocity=", game.car.velocity)
        check(coordinate * float(test_case["sign"]) <= limit + 0.2, "Car crossed " + str(test_case["name"]) + " wall")
        check(position.y > -0.5, "Car fell through floor at " + str(test_case["name"]) + " wall")

    game.restart_race()
    await wait_physics(3)
    check(game.car.global_position.distance_to(HandlingLabTrack.START_POSITION) < 1.0, "Arena reset did not restore start")
    check(game.car.get_surface_kind() == "asphalt", "Arena reset did not restore asphalt readout")
    check(is_zero_approx(game.race_time), "Arena reset advanced timer")
    for track_type in range(RaceTrack.TRACK_COUNT):
        check(transient.get_times(track_type).is_empty(), "Wall/reset test wrote a record")
    print("HANDLING_LAB_WALL_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
