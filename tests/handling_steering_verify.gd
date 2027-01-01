extends SceneTree

var failures: Array[String] = []
var game: Node3D
var transient: BestTimes
var save_path: String


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("HANDLING_STEERING_CHECK_FAILED ", message)


func process_frames(count: int) -> void:
    for index in range(count):
        await process_frame


func physics_frames(count: int) -> void:
    for index in range(count):
        await physics_frame


func key_event(key: int) -> InputEventKey:
    var event: InputEventKey = InputEventKey.new()
    event.physical_keycode = key
    event.pressed = true
    return event


func check_control_rect(control: Control, label: String) -> void:
    check(control != null, label + " is missing")
    if control == null:
        return
    var rect: Rect2 = control.get_global_rect()
    print(label, rect)
    check(rect.position.x >= -1.0 and rect.position.y >= -1.0, label + " starts outside the viewport")
    check(rect.end.x <= 1281.0 and rect.end.y <= 721.0, label + " exceeds 1280x720")


func install_game() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    # Inject isolated bindings before _ready so direct runs never touch real saves.
    var bindings: ControlBindings = ControlBindings.new()
    bindings.save_path = save_path
    bindings.reset_defaults()
    bindings.save_to_disk()
    game.control_bindings = bindings
    root.add_child(game)
    transient = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    game.show_mode_menu()
    await process_frames(3)


func angle_matches(actual: float, expected_degrees: float) -> bool:
    return absf(actual - deg_to_rad(expected_degrees)) < 0.0001


func slider_matches(slider: HSlider, expected_degrees: float) -> bool:
    # Catalog defaults are displayed precisely; the handle snaps to its step.
    return absf(slider.value - expected_degrees) <= slider.step * 0.5 + 0.0001


func probe_grip_response(front_percent: float, rear_percent: float) -> Dictionary:
    var probe: RacerCar = RacerCar.new()
    root.add_child(probe)
    probe._configure_handling()
    probe.max_steer_angle = deg_to_rad(40.0)
    probe._surface_mu = 0.6
    probe.global_transform = Transform3D.IDENTITY
    # Saturate both axles without hitting the yaw clamp or the 18-degree slip correction.
    probe.velocity = Vector3(-5.0, 0.0, -20.0)
    probe._steering = 1.0
    probe._yaw_rate = 1.0
    probe._deceleration_assist = 0.0
    probe.set_handling_grip_percent(front_percent, rear_percent)
    probe._update_grounded_motion(1.0 / 60.0, true, 0.0)
    var response: Dictionary = {
        "lateral_acceleration": probe._lateral_acceleration,
        "yaw_rate": probe._yaw_rate,
        "lateral_speed": probe._lateral_speed,
        "velocity_x": probe.velocity.x,
    }
    root.remove_child(probe)
    probe.free()
    return response


func _run() -> void:
    save_path = "/tmp/basic-racer-handling-steering-%d.cfg" % OS.get_process_id()
    await install_game()
    var steering_panel: PanelContainer = game.menu.find_child("HandlingSteeringPanel", true, false) as PanelContainer
    var slider: HSlider = game.menu.find_child("HandlingSteeringSlider", true, false) as HSlider
    var front_grip_slider: HSlider = game.menu.find_child("HandlingFrontGripSlider", true, false) as HSlider
    var rear_grip_slider: HSlider = game.menu.find_child("HandlingRearGripSlider", true, false) as HSlider
    var front_grip_value_label: Label = game.menu.find_child("HandlingFrontGripValue", true, false) as Label
    var rear_grip_value_label: Label = game.menu.find_child("HandlingRearGripValue", true, false) as Label
    var value_label: Label = game.menu.find_child("HandlingSteeringValue", true, false) as Label
    var default_label: Label = game.menu.find_child("HandlingSteeringDefault", true, false) as Label
    var reset_button: Button = game.menu.find_child("HandlingSteeringReset", true, false) as Button
    var resume_button: Button = game.menu.find_child("HandlingSteeringResume", true, false) as Button
    var driver_preview: DriverPreview = game.menu._driver_preview
    check(steering_panel != null and slider != null and reset_button != null and resume_button != null
        and front_grip_slider != null and rear_grip_slider != null,
        "Handling steering and grip controls are incomplete")
    check(game._handling_steering_overrides.is_empty(), "A fresh game retained steering overrides")
    check(game._handling_grip_overrides.is_empty(), "A fresh game retained grip overrides")
    check(is_equal_approx(game.car.get_front_grip_percent(), 100.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 100.0),
        "Normal startup changed the catalog grip levels")
    check(not game.car.is_handling_test_active(), "Normal startup enabled Handling Lab steering")
    check(angle_matches(game.car.max_steer_angle, game.car.get_standard_steering_degrees()),
        "Normal startup changed the catalog steering angle")

    game.show_track_menu()
    await process_frames(2)
    check(not steering_panel.visible and driver_preview.visible,
        "Normal track menu did not retain the driver preview")
    check_control_rect(game.menu.find_child("MenuPanel", true, false) as Control,
        "STEERING_NORMAL_MENU_RECT ")

    game.start_race(RaceTrack.TrackType.HANDLING)
    await physics_frames(3)
    var serrano_style: int = CarCatalog.DEFAULT_STYLE
    var serrano_default: float = game.car.get_standard_steering_degrees()
    check(game.car.is_handling_test_active(), "Handling Lab did not activate its steering test mode")
    check(angle_matches(game.car.max_steer_angle, serrano_default),
        "Handling Lab did not begin at the current car's default")
    check(is_equal_approx(slider.min_value, RacerCar.TEST_STEERING_MIN_DEG)
        and is_equal_approx(slider.max_value, RacerCar.TEST_STEERING_MAX_DEG)
        and is_equal_approx(slider.step, 0.5), "Steering slider range or step is wrong")
    check(is_equal_approx(front_grip_slider.min_value, RacerCar.TEST_GRIP_MIN_PERCENT)
        and is_equal_approx(front_grip_slider.max_value, RacerCar.TEST_GRIP_MAX_PERCENT)
        and is_equal_approx(front_grip_slider.step, RacerCar.TEST_GRIP_STEP_PERCENT)
        and is_equal_approx(rear_grip_slider.min_value, RacerCar.TEST_GRIP_MIN_PERCENT)
        and is_equal_approx(rear_grip_slider.max_value, RacerCar.TEST_GRIP_MAX_PERCENT)
        and is_equal_approx(rear_grip_slider.step, RacerCar.TEST_GRIP_STEP_PERCENT),
        "Front/rear grip slider ranges or steps are wrong")
    check(is_equal_approx(game.car.get_front_grip_percent(), 100.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 100.0),
        "Handling Lab did not begin at 100% front/rear grip")
    var default_grip_limits: PackedFloat64Array = game.car._calculate_grip_limits()
    var legacy_load_sensitivity: float = 1.0 - minf(
        0.22, absf(game.car._left_load_ratio - 0.5) * 0.44
    )
    var legacy_grip_assist: float = 1.0 + game.car.deceleration_grip_boost * game.car._deceleration_assist
    var legacy_front_limit: float = game.car._surface_mu * RacerCar.GRAVITY \
        * game.car._front_load_ratio * legacy_load_sensitivity * legacy_grip_assist
    var legacy_rear_limit: float = game.car._surface_mu * RacerCar.GRAVITY \
        * game.car._rear_load_ratio * legacy_load_sensitivity * legacy_grip_assist
    check(default_grip_limits[0] == legacy_front_limit and default_grip_limits[1] == legacy_rear_limit,
        "Default grip limits lost full precision or changed the legacy force calculation")
    var default_front_stiffness: float = game.car.front_cornering_stiffness
    var default_rear_stiffness: float = game.car.rear_cornering_stiffness

    var resume_position: Vector3 = game.car.global_position
    game.race_time = 12.5
    game.show_track_menu()
    await process_frames(3)
    check(steering_panel.is_visible_in_tree() and not driver_preview.visible,
        "Handling Lab menu did not replace the driver preview with the test panel")
    check(slider_matches(slider, serrano_default),
        "Handling Lab slider did not load the current car default")
    check(default_label.text.contains("%.1f" % serrano_default),
        "Handling Lab default label is wrong: " + default_label.text)
    check(root.gui_get_focus_owner() == slider, "Handling Lab slider did not receive keyboard focus")
    check_control_rect(steering_panel, "STEERING_PANEL_RECT ")
    check_control_rect(game.menu.find_child("MenuPanel", true, false) as Control,
        "STEERING_LAB_MENU_RECT ")

    slider.value = 40.0
    await process_frames(2)
    check(angle_matches(game.car.max_steer_angle, 40.0), "Slider did not update the physical steering angle")
    check(is_equal_approx(float(game._handling_steering_overrides.get(serrano_style, -1.0)), 40.0),
        "Slider did not store the current car's session override")
    check(value_label.text == "40.0°", "Slider value label did not update: " + value_label.text)
    check(game.surface_label.text.contains("40.0°"), "Handling Lab HUD did not show the test angle")

    front_grip_slider.value = 120.0
    rear_grip_slider.value = 80.0
    await process_frames(2)
    check(is_equal_approx(game.car.get_front_grip_percent(), 120.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 80.0),
        "Grip sliders did not update the independent axle scales")
    var stored_grip: Vector2 = game._handling_grip_overrides.get(serrano_style, Vector2.ZERO)
    check(is_equal_approx(stored_grip.x, 120.0) and is_equal_approx(stored_grip.y, 80.0),
        "Grip sliders did not store the per-car session override")
    check(front_grip_value_label.text == "120%" and rear_grip_value_label.text == "80%",
        "Grip value labels did not update")
    check(game.surface_label.text.contains("120%") and game.surface_label.text.contains("80%"),
        "Handling Lab HUD did not show front/rear grip")
    var adjusted_grip_limits: PackedFloat64Array = game.car._calculate_grip_limits()
    check(absf(adjusted_grip_limits[0] - default_grip_limits[0] * 1.2) < 0.0001,
        "Front 120% did not produce exactly 1.2 times the front force limit")
    check(absf(adjusted_grip_limits[1] - default_grip_limits[1] * 0.8) < 0.0001,
        "Rear 80% did not produce exactly 0.8 times the rear force limit")
    check(is_equal_approx(game.car.front_cornering_stiffness, default_front_stiffness)
        and is_equal_approx(game.car.rear_cornering_stiffness, default_rear_stiffness),
        "Grip-force sliders incorrectly changed cornering stiffness")
    var baseline_response: Dictionary = probe_grip_response(100.0, 100.0)
    var front_response: Dictionary = probe_grip_response(120.0, 100.0)
    var rear_response: Dictionary = probe_grip_response(100.0, 80.0)
    var combined_response: Dictionary = probe_grip_response(120.0, 80.0)
    print("GRIP_AB baseline=", baseline_response, " front120=", front_response,
        " rear80=", rear_response, " combined=", combined_response)
    for response in [baseline_response, front_response, rear_response, combined_response]:
        check(absf(float(response["yaw_rate"])) < RacerCar.NORMAL_YAW_LIMIT - 0.0001,
            "Grip probe yaw hit the stability clamp instead of measuring tire response")
    for channel in ["lateral_acceleration", "yaw_rate", "lateral_speed", "velocity_x"]:
        check(absf(float(front_response[channel]) - float(baseline_response[channel])) > 0.0001,
            "Front grip did not change dynamic " + channel)
        check(absf(float(rear_response[channel]) - float(baseline_response[channel])) > 0.0001,
            "Rear grip did not change dynamic " + channel)
        check(absf(float(combined_response[channel]) - float(baseline_response[channel])) > 0.0001,
            "Combined grip did not change dynamic " + channel)

    # With the menu paused, verify the exact same calculated angle reaches the
    # visible front wheels. Normal tracks retain their legacy visual angle.
    game.car._steering = 1.0
    game.car.speed = 0.0
    game.car._deceleration_assist = 0.0
    game.car._refresh_steering_visuals()
    var front_wheel: RacerCar.WheelState = null
    for wheel in game.car._wheel_states:
        if wheel.front:
            front_wheel = wheel
            break
    check(front_wheel != null, "No front wheel is available for the visual steering check")
    if front_wheel != null:
        check(absf(front_wheel.pivot.rotation.y + deg_to_rad(40.0)) < 0.0001,
            "Visible front wheel did not follow the 40-degree test angle")
    check(angle_matches(game.car._calculate_steer_angle(), 40.0),
        "Low-speed physics angle does not match the slider")
    game.car.speed = 20.0
    var expected_at_speed: float = 40.0 / (1.0 + 20.0 * 0.035)
    check(angle_matches(game.car._calculate_steer_angle(), expected_at_speed),
        "Speed-dependent steering attenuation changed")
    game.car._refresh_steering_visuals()
    if front_wheel != null:
        check(absf(front_wheel.pivot.rotation.y + deg_to_rad(expected_at_speed)) < 0.0001,
            "Visible wheel did not follow speed-dependent steering")
    game.car.speed = 0.0
    game.car._steering = 0.0
    game.car._refresh_steering_visuals()

    resume_button.pressed.emit()
    await physics_frames(3)
    check(game.race_active and not game.menu.visible, "Resume button did not resume the Handling Lab")
    check(game.current_track_type == RaceTrack.TrackType.HANDLING,
        "Resume changed the current track")
    check(angle_matches(game.car.max_steer_angle, 40.0), "Resume lost the test steering angle")
    check(is_equal_approx(game.car.get_front_grip_percent(), 120.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 80.0),
        "Resume lost the front/rear grip overrides")
    check(is_equal_approx(game.race_time, 12.5), "Resume restarted the session timer")
    check(game.car.global_position.distance_to(resume_position) < 0.20,
        "Resume restarted the car position")

    game.show_track_menu()
    await process_frames(2)
    game.menu._input(key_event(KEY_ESCAPE))
    await process_frames(2)
    check(game.race_active and not game.menu.visible, "Esc did not resume the Handling Lab")
    check(angle_matches(game.car.max_steer_angle, 40.0), "Esc resume lost the test angle")

    # A moving car must keep its complete dynamic state while the live menu is
    # open, including when the steering value changes before an Esc resume.
    game.car.speed = 12.0
    game.car.velocity = -game.car.global_transform.basis.z * 12.0
    game.car._lateral_speed = 1.25
    game.car._yaw_rate = 0.35
    game.car._steering = 0.4
    game.car._deceleration_assist = 0.5
    game.race_time = 20.0
    var moving_position: Vector3 = game.car.global_position
    var moving_velocity: Vector3 = game.car.velocity
    game.show_track_menu()
    await process_frames(2)
    check(is_equal_approx(game.car.speed, 12.0), "Lab menu cleared scalar speed")
    check(game.car.velocity.distance_to(moving_velocity) < 0.0001, "Lab menu cleared velocity")
    check(is_equal_approx(game.car._lateral_speed, 1.25)
        and is_equal_approx(game.car._yaw_rate, 0.35)
        and is_equal_approx(game.car._steering, 0.4)
        and is_equal_approx(game.car._deceleration_assist, 0.5),
        "Lab menu cleared steering dynamics or deceleration assistance")
    check(game.car.global_position.distance_to(moving_position) < 0.0001
        and is_equal_approx(game.race_time, 20.0), "Lab menu moved the car or restarted its timer")
    slider.value = 42.0
    await process_frames(2)
    check(is_equal_approx(game.car.speed, 12.0)
        and game.car.velocity.distance_to(moving_velocity) < 0.0001
        and is_equal_approx(game.car._steering, 0.4),
        "Changing the slider cleared the paused car's dynamics")
    slider.value = 40.0
    await process_frames(2)
    game.menu._input(key_event(KEY_ESCAPE))
    check(game.race_active and is_equal_approx(game.car.speed, 12.0)
        and game.car.velocity.distance_to(moving_velocity) < 0.0001
        and is_equal_approx(game.car._lateral_speed, 1.25)
        and is_equal_approx(game.car._yaw_rate, 0.35)
        and is_equal_approx(game.car._steering, 0.4)
        and is_equal_approx(game.car._deceleration_assist, 0.5)
        and is_equal_approx(game.race_time, 20.0),
        "Esc resume did not preserve the moving car's dynamic state")
    await physics_frames(2)
    check(game.car.speed > 0.0 and game.car.velocity.length() > 0.0
        and game.car.global_position.distance_to(moving_position) > 0.001,
        "Resumed moving car did not continue moving")
    check(angle_matches(game.car.max_steer_angle, 40.0), "Moving resume lost the test angle")
    check(is_equal_approx(game.car.get_front_grip_percent(), 120.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 80.0),
        "Moving resume lost the axle grip overrides")

    # A second car starts at its own default, receives an independent override,
    # and gets the first car's value back when reselected.
    game.show_track_menu()
    await process_frames(2)
    var facho_style: int = CarCatalog.style_for_index(1)
    game.menu._select_car(facho_style)
    await process_frames(2)
    var facho_default: float = game.car.get_standard_steering_degrees()
    check(angle_matches(game.car.max_steer_angle, facho_default),
        "Switching cars leaked the previous car's override")
    check(slider_matches(slider, facho_default), "Slider did not load the second car's default")
    check(is_equal_approx(game.car.get_front_grip_percent(), 100.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 100.0)
        and is_equal_approx(front_grip_slider.value, 100.0)
        and is_equal_approx(rear_grip_slider.value, 100.0),
        "Switching cars leaked the previous car's grip override")
    slider.value = 45.0
    await process_frames(2)
    check(angle_matches(game.car.max_steer_angle, 45.0), "Second car override was not applied")
    front_grip_slider.value = 130.0
    rear_grip_slider.value = 70.0
    await process_frames(2)
    check(is_equal_approx(game.car.get_front_grip_percent(), 130.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 70.0),
        "Second car's independent grip override was not applied")
    game.menu._select_car(serrano_style)
    await process_frames(2)
    check(angle_matches(game.car.max_steer_angle, 40.0), "First car's override was not restored")
    check(is_equal_approx(slider.value, 40.0), "Slider did not restore the first car's override")
    check(is_equal_approx(game.car.get_front_grip_percent(), 120.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 80.0)
        and is_equal_approx(front_grip_slider.value, 120.0)
        and is_equal_approx(rear_grip_slider.value, 80.0),
        "First car's grip override was not restored")

    # Enter a normal track directly with non-default grip on the SAME car.
    game.start_race(RaceTrack.TrackType.ALPINE)
    await physics_frames(3)
    check(not game.car.is_handling_test_active(),
        "Direct lab-to-normal transition retained Handling Lab mode")
    check(angle_matches(game.car.max_steer_angle, serrano_default),
        "Direct lab-to-normal transition retained test steering")
    check(is_equal_approx(game.car.get_front_grip_percent(), 100.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 100.0),
        "Direct lab-to-normal transition retained non-default grip")
    game.start_race(RaceTrack.TrackType.HANDLING)
    await physics_frames(3)
    check(angle_matches(game.car.max_steer_angle, 40.0)
        and is_equal_approx(game.car.get_front_grip_percent(), 120.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 80.0),
        "Returning to the lab did not restore the same car's overrides")
    game.show_track_menu()
    await process_frames(2)

    reset_button.pressed.emit()
    await process_frames(2)
    check(angle_matches(game.car.max_steer_angle, serrano_default), "Reset did not restore the catalog angle")
    check(not game._handling_steering_overrides.has(serrano_style), "Reset retained the session override")
    check(not game._handling_grip_overrides.has(serrano_style)
        and is_equal_approx(game.car.get_front_grip_percent(), 100.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 100.0)
        and is_equal_approx(front_grip_slider.value, 100.0)
        and is_equal_approx(rear_grip_slider.value, 100.0),
        "Reset did not restore 100% front/rear grip")
    check(slider_matches(slider, serrano_default), "Reset did not update the slider")
    check(game.car.is_handling_test_active(), "Reset incorrectly left Handling Lab test mode")

    game.start_race(RaceTrack.TrackType.ALPINE)
    await physics_frames(3)
    check(not game.car.is_handling_test_active(), "Normal race retained Handling Lab test mode")
    check(angle_matches(game.car.max_steer_angle, serrano_default),
        "Normal race retained a test steering override")
    game.show_track_menu()
    await process_frames(2)
    check(not steering_panel.visible and driver_preview.visible,
        "Normal menu did not restore the driver preview after the lab")
    game.menu._select_car(facho_style)
    await process_frames(2)
    check(angle_matches(game.car.max_steer_angle, facho_default),
        "Normal race used another car's saved lab override")
    check(is_equal_approx(game.car.get_front_grip_percent(), 100.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 100.0),
        "Normal race used another car's saved grip override")
    game.car._steering = 1.0
    game.car.speed = 0.0
    check(is_equal_approx(game.car._steering_visual_angle(), RacerCar.VISUAL_STEERING_ANGLE),
        "Normal-track visual steering changed")
    game.car._steering = 0.0

    game.start_race(RaceTrack.TrackType.HANDLING)
    await physics_frames(3)
    check(angle_matches(game.car.max_steer_angle, 45.0),
        "Returning to the lab did not restore that car's session override")
    check(is_equal_approx(game.car.get_front_grip_percent(), 130.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 70.0),
        "Returning to the lab did not restore that car's grip override")

    game.queue_free()
    await process_frames(2)
    await install_game()
    check(game._handling_steering_overrides.is_empty(), "Steering overrides survived a game restart")
    check(game._handling_grip_overrides.is_empty(), "Grip overrides survived a game restart")
    game.start_race(RaceTrack.TrackType.HANDLING)
    await physics_frames(3)
    check(angle_matches(game.car.max_steer_angle, game.car.get_standard_steering_degrees()),
        "A new game did not restore catalog steering")
    check(is_equal_approx(game.car.get_front_grip_percent(), 100.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 100.0),
        "A new game did not restore 100% front/rear grip")
    for track_type in range(RaceTrack.TRACK_COUNT):
        check(transient.get_times(track_type).is_empty(), "Steering tests wrote a best time")

    print("HANDLING_STEERING_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    DirAccess.remove_absolute(save_path)
    quit(0 if failures.is_empty() else 1)
