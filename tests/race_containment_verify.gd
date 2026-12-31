extends SceneTree

var game: Node3D
var failures: Array[String] = []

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

func verify_reset(label: String) -> void:
    game.restart_race()
    var start: Vector3 = game.track.get_start_transform().origin
    check(game.car.global_position.distance_to(start) < 0.001, label + ": invalid reset")
    check(game.car.velocity.length_squared() < 0.000001, label + ": reset retained velocity")
    await physics_frames(3)

func wall_case(track_type: int, progress: float, side: float) -> void:
    var track: RaceTrack = game.track
    var car: RacerCar = game.car
    var label: String = "%s p=%.3f side=%d" % [RaceTrack.get_track_name(track_type), progress, int(side)]
    var spawn: Transform3D = track.get_transform_at(progress)
    var forward: Vector3 = -spawn.basis.z
    var outward: Vector3 = track.normal_at(progress) * side
    spawn.origin += Vector3.UP * 0.35
    release_inputs()
    car.reset_to(spawn)
    car.velocity = outward * 18.0 + forward * 4.0
    await physics_frames(2)
    var maximum_distance: float = 0.0
    var minimum_clearance: float = INF
    var natural_contact: bool = false
    var terrain_contact: bool = false
    var verge_distance: float = float(RaceTrack.VERGE_DISTANCES[-1])
    for frame in range(180):
        await physics_frame
        var info: Dictionary = track.get_track_info(car.global_position)
        var distance: float = float(info["distance"])
        maximum_distance = maxf(maximum_distance, distance)
        var expected_surface: float
        if distance <= track.track_width * 0.5 + verge_distance:
            var center: Vector3 = track.center_at(float(info["progress"]))
            var lateral: Vector3 = track.normal_at(float(info["progress"]))
            var local_side: float = 1.0 if (car.global_position - center).dot(lateral) >= 0.0 else -1.0
            var edge_distance: float = clampf(distance - track.track_width * 0.5, 0.0, verge_distance)
            expected_surface = track.verge_point(float(info["progress"]), local_side, edge_distance).y
        else:
            expected_surface = track.terrain_height_at(car.global_position)
        minimum_clearance = minf(minimum_clearance, car.global_position.y - expected_surface)
        for hit_index in range(car.get_slide_collision_count()):
            var hit: KinematicCollision3D = car.get_slide_collision(hit_index)
            var collider: Node = hit.get_collider() as Node
            var collider_name: String = collider.name if collider != null else ""
            natural_contact = natural_contact or collider_name.begins_with("NaturalVergeCollision")
            terrain_contact = terrain_contact or collider_name == "RollingTerrainCollision"
    var runoff_limit: float = track.track_width * 0.5 + 100.0
    var final_ground: float = track.terrain_height_at(car.global_position)
    check(natural_contact or terrain_contact, label + ": no natural collision contact")
    check(maximum_distance <= runoff_limit, label + ": escaped natural runoff max_distance=" + str(maximum_distance))
    check(minimum_clearance > -0.75, label + ": fell below surface clearance=" + str(minimum_clearance))
    check(car.global_position.y >= final_ground - 0.75, label + ": below final terrain")
    check(car.global_position.y > RaceTrack.GROUND_Y - 0.5, label + ": fell through world")
    print("CONTAINMENT_WALL ", label, " max_distance=", maximum_distance, " runoff_limit=", runoff_limit,
        " min_clearance=", minimum_clearance, " natural=", natural_contact, " terrain=", terrain_contact,
        " final_y=", car.global_position.y, " final_ground=", final_ground, " grounded=", car._grounded,
        " on_floor=", car.is_on_floor(), " air_time=", car.get_air_time(), " velocity=", car.velocity)
    await verify_reset(label)

func drop_case(track_type: int, progress: float, side: float) -> void:
    var track: RaceTrack = game.track
    var car: RacerCar = game.car
    var label: String = "%s p=%.3f side=%d" % [RaceTrack.get_track_name(track_type), progress, int(side)]
    var spawn: Vector3 = track.verge_point(progress, side, 12.0)
    spawn.y = track.terrain_height_at(spawn) + 4.0
    release_inputs()
    car.reset_to(Transform3D(Basis.IDENTITY, spawn))
    var minimum_y: float = spawn.y
    var minimum_clearance: float = INF
    var surface_contact: bool = false
    for frame in range(180):
        await physics_frame
        minimum_y = minf(minimum_y, car.global_position.y)
        var ground: float = track.terrain_height_at(car.global_position)
        minimum_clearance = minf(minimum_clearance, car.global_position.y - ground)
        surface_contact = surface_contact or car._grounded or car.is_on_floor()
        for hit_index in range(car.get_slide_collision_count()):
            var hit: KinematicCollision3D = car.get_slide_collision(hit_index)
            var collider: Node = hit.get_collider() as Node
            var collider_name: String = collider.name if collider != null else ""
            surface_contact = surface_contact or collider_name == "RollingTerrainCollision" or collider_name.begins_with("NaturalVergeCollision")
    var ground: float = track.terrain_height_at(car.global_position)
    check(surface_contact, label + ": no terrain contact after drop")
    check(minimum_clearance > -0.75, label + ": fell through terrain clearance=" + str(minimum_clearance))
    check(car.global_position.y >= ground - 0.75, label + ": below terrain final_y=" + str(car.global_position.y) + " ground=" + str(ground))
    check(minimum_y > RaceTrack.GROUND_Y - 0.5, label + ": fell through terrain min_y=" + str(minimum_y))
    print("CONTAINMENT_DROP ", label, " final_y=", car.global_position.y, " ground=", ground,
        " min_y=", minimum_y, " min_clearance=", minimum_clearance, " contact=", surface_contact,
        " grounded=", car._grounded, " on_floor=", car.is_on_floor(), " air_time=", car.get_air_time())
    await verify_reset(label)

func _run() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    game.menu._select_car(RacerCar.CarStyle.PITANGA)
    release_inputs()
    for track_type in [RaceTrack.TrackType.ALPINE, RaceTrack.TrackType.CANYON, RaceTrack.TrackType.RALLY]:
        game.start_race(track_type)
        await physics_frames(10)
        var progress_values: Array[float] = [0.18, 0.56, 0.82]
        if track_type == RaceTrack.TrackType.RALLY:
            for zone in game.track.get_jump_zones():
                progress_values.append(float(zone["lip"]))
        for progress in progress_values:
            for side in [-1.0, 1.0]:
                await wall_case(track_type, progress, side)
                await drop_case(track_type, progress, side)
        game.show_track_menu()
        await process_frame
    release_inputs()
    print("RACE_CONTAINMENT_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
