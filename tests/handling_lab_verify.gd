extends SceneTree

var failures: Array[String] = []
var game: Node3D
var transient: BestTimes


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("CHECK_FAILED ", message)


func key_event(key: int) -> InputEventKey:
    var event: InputEventKey = InputEventKey.new()
    event.physical_keycode = key
    event.pressed = true
    return event


func wait_physics(count: int) -> void:
    for index in range(count):
        await physics_frame


func _run() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    transient = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    await process_frame
    await process_frame

    check(RaceTrack.MENU_TRACK_COUNT == 4, "Menu does not expose four tracks")
    check(RaceTrack.TRACK_COUNT == 3, "Timed record count changed")
    check(game.menu._time_labels.size() == 3, "Handling Lab polluted best-time tables")
    check(game.menu.find_child("TrackButton_3", true, false) != null, "Handling Lab button is missing")
    game.show_track_menu()
    await process_frame
    await process_frame
    var panel: Control = game.menu.find_child("MenuPanel", true, false) as Control
    if panel != null:
        print("HANDLING_MENU_RECT ", panel.get_global_rect())
        check(panel.get_global_rect().position.x >= -1.0 and panel.get_global_rect().position.y >= -1.0, "Menu starts outside viewport")
        check(panel.get_global_rect().end.x <= 1281.0 and panel.get_global_rect().end.y <= 721.0, "Menu exceeds viewport: " + str(panel.get_global_rect()))

    game.menu._input(key_event(KEY_4))
    await process_frame
    await wait_physics(8)
    check(game.race_active, "Quick key 4 did not start the arena")
    check(game.current_track_type == RaceTrack.TrackType.HANDLING, "Quick key 4 selected the wrong track")
    check(game.track is HandlingLabTrack, "Arena did not use HandlingLabTrack")
    check(game.track.is_handling_lab(), "Arena type query failed")
    check(game.track.get_length() == 0.0, "Arena should not have a lap length")
    check(game.car.global_position.distance_to(HandlingLabTrack.START_POSITION) < 2.0, "Car did not spawn at arena start")

    var expected = {
        "asphalt": Vector3(0.0, 0.0, 20.0),
        "dirt": Vector3(-50.0, 0.0, 20.0),
        "grass": Vector3(50.0, 0.0, 20.0),
        "sand": Vector3(-92.0, 0.0, 20.0),
        "ice": Vector3(92.0, 0.0, 20.0),
    }
    for kind in expected:
        var info: Dictionary = game.track.get_surface_info(expected[kind])
        print("SURFACE_QUERY ", kind, " -> ", info)
        check(str(info.get("kind", "")) == kind, "Wrong surface query for " + kind)
        check(bool(info.get("on_track", false)), "Arena surface is not driveable: " + kind)
    check(str(game.track.get_surface_info(Vector3(0.0, 0.0, 78.0)).get("kind", "")) == "grass", "Open runoff query failed")
    check(str(game.track.get_surface_info(Vector3(500.0, 0.0, 0.0)).get("kind", "")) == "offroad", "Outside arena query failed")

    var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
    for kind in expected:
        var point: Vector3 = expected[kind]
        var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(point + Vector3.UP * 5.0, point + Vector3.DOWN * 2.0)
        var hit: Dictionary = space.intersect_ray(query)
        check(not hit.is_empty(), "No floor collision below " + kind)
        if not hit.is_empty():
            check(absf(float(hit["position"].y)) < 0.15, "Arena floor is not flat at " + kind + ": " + str(hit["position"]))

    var speeds: Dictionary = {}
    var mus: Dictionary = {}
    for kind in expected:
        var point: Vector3 = expected[kind]
        point.z = 48.0
        game.car.reset_to(Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.16))
        Input.action_press(&"accelerate")
        await wait_physics(60)
        Input.action_release(&"accelerate")
        speeds[kind] = game.car.speed
        mus[kind] = game.car._surface_mu
        print("SURFACE_DRIVE ", kind, " speed=", game.car.speed, " kmh=", game.car.get_speed_kmh(), " mu=", game.car._surface_mu, " label=", game.car.get_surface_name(), " pos=", game.car.global_position)
        check(game.car.get_surface_kind() == kind, "Car did not retain surface " + kind)
        check(game.car.global_position.y > -0.5, "Car fell through arena on " + kind)
    check(float(speeds["asphalt"]) > float(speeds["sand"]), "Asphalt and sand acceleration are not distinct")
    check(float(mus["asphalt"]) > float(mus["ice"]), "Ice does not reduce grip")
    check(float(mus["dirt"]) != float(mus["asphalt"]), "Dirt does not change grip")

    var time_before: float = game.race_time
    await wait_physics(30)
    check(is_equal_approx(time_before, game.race_time), "Free roam advanced the lap timer")
    for track_type in range(RaceTrack.TRACK_COUNT):
        check(transient.get_times(track_type).is_empty(), "Free roam wrote a race record")
    check(transient.get_times(RaceTrack.TrackType.HANDLING).is_empty(), "Free roam created a Handling Lab record")

    # Verify the solid perimeter with rays in all four directions.
    for point in [Vector3(-109.0, 1.0, 0.0), Vector3(109.0, 1.0, 0.0), Vector3(0.0, 1.0, -79.0), Vector3(0.0, 1.0, 79.0)]:
        var direction: Vector3 = Vector3(signf(point.x), 0.0, signf(point.z))
        var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(point, point + direction * 4.0)
        var hit: Dictionary = space.intersect_ray(query)
        check(not hit.is_empty(), "Perimeter collision missing at " + str(point))

    game.show_track_menu()
    await process_frame
    game.start_race(RaceTrack.TrackType.ALPINE)
    await wait_physics(4)
    check(not game.track.is_handling_lab(), "Switching back to Alpine failed")
    check(game.track.get_length() > 800.0, "Existing Alpine layout was damaged")
    check(game.menu._time_labels.size() == 3, "Record tables changed after track switch")

    print("HANDLING_LAB_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
