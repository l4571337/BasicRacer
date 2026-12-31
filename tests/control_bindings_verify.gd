extends SceneTree

var failures: Array[String] = []
var game: Node3D


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("CONTROL_CHECK_FAILED ", message)


func write_values(path: String, values: Dictionary) -> void:
    var config: ConfigFile = ConfigFile.new()
    for action in values:
        config.set_value("bindings", action, values[action])
    check(config.save(path) == OK, "Could not write test config " + path)


func load_values(path: String, values: Dictionary) -> ControlBindings:
    write_values(path, values)
    var bindings: ControlBindings = ControlBindings.new()
    bindings.save_path = path
    bindings.load_from_disk()
    return bindings


func check_keys(bindings: ControlBindings, action: String, expected: Array, label: String) -> void:
    check(bindings.get_keys(action) == expected, label + ": unexpected " + action + " keys " + str(bindings.get_keys(action)))


func has_physical_key(action: String, key: int) -> bool:
    for event in InputMap.action_get_events(action):
        var key_event: InputEventKey = event as InputEventKey
        if key_event != null and key_event.physical_keycode == key:
            return true
    return false


func verify_migration() -> void:
    var defaults: ControlBindings = ControlBindings.new()
    check_keys(defaults, "brake", [KEY_S, KEY_DOWN], "fresh defaults")
    check_keys(defaults, "slide", [KEY_SPACE], "fresh defaults")
    check(ControlBindings.ACTIONS.has("slide") and ControlBindings.EDITABLE_ACTIONS.has("slide"), "Slide action is not editable")

    var legacy_default: ControlBindings = load_values(
        "/tmp/basic-racer-control-tests/control-legacy-default.cfg",
        {"brake": [KEY_S, KEY_DOWN, KEY_SPACE]}
    )
    check_keys(legacy_default, "brake", [KEY_S, KEY_DOWN], "legacy default")
    check_keys(legacy_default, "slide", [KEY_SPACE], "legacy default")

    var custom_values: Dictionary = {
        "accelerate": [KEY_I, KEY_UP],
        "brake": [KEY_K, KEY_J, KEY_X],
        "steer_left": [KEY_A, KEY_LEFT],
        "steer_right": [KEY_D, KEY_RIGHT],
        "reset": [KEY_T],
    }
    var custom: ControlBindings = load_values("/tmp/basic-racer-control-tests/control-legacy-custom.cfg", custom_values)
    check_keys(custom, "accelerate", [KEY_I, KEY_UP], "legacy custom")
    check_keys(custom, "brake", [KEY_K, KEY_J], "legacy custom")
    check_keys(custom, "slide", [KEY_X], "legacy custom")
    check_keys(custom, "reset", [KEY_T], "legacy custom")

    var roundtrip_path: String = "/tmp/basic-racer-control-tests/control-new-roundtrip.cfg"
    custom.save_path = roundtrip_path
    check(custom.save_to_disk() == OK, "New-format save failed")
    var roundtrip: ControlBindings = ControlBindings.new()
    roundtrip.save_path = roundtrip_path
    roundtrip.load_from_disk()
    check_keys(roundtrip, "accelerate", [KEY_I, KEY_UP], "new roundtrip")
    check_keys(roundtrip, "brake", [KEY_K, KEY_J], "new roundtrip")
    check_keys(roundtrip, "slide", [KEY_X], "new roundtrip")
    check_keys(roundtrip, "reset", [KEY_T], "new roundtrip")

    var malformed: ControlBindings = load_values(
        "/tmp/basic-racer-control-tests/control-malformed.cfg",
        {"accelerate": [KEY_I, KEY_UP], "brake": ["bad", KEY_J, KEY_X]}
    )
    check_keys(malformed, "brake", [KEY_S, KEY_DOWN], "malformed legacy")
    check_keys(malformed, "slide", [KEY_SPACE], "malformed legacy")
    check_keys(malformed, "accelerate", [KEY_I, KEY_UP], "malformed legacy")

    var duplicate: ControlBindings = load_values(
        "/tmp/basic-racer-control-tests/control-duplicate.cfg",
        {"accelerate": [KEY_I, KEY_UP], "brake": [KEY_S, KEY_DOWN], "slide": [KEY_S]}
    )
    check_keys(duplicate, "accelerate", [KEY_W, KEY_UP], "duplicate fallback")
    check_keys(duplicate, "brake", [KEY_S, KEY_DOWN], "duplicate fallback")
    check_keys(duplicate, "slide", [KEY_SPACE], "duplicate fallback")
    print("CONTROL_MIGRATION_OK cases=6")


func verify_menu() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    await process_frame
    await process_frame
    game.menu._show_controls_page()
    await process_frame
    await process_frame

    check(game.menu.find_child("Binding_brake_0", true, false) != null, "Brake slot zero is missing")
    check(game.menu.find_child("Binding_brake_1", true, false) != null, "Brake slot one is missing")
    check(game.menu.find_child("Binding_slide_0", true, false) != null, "Slide button is missing")
    check(game.menu.find_child("Binding_brake_2", true, false) == null, "Legacy brake slot two still exists")
    var panel: Control = game.menu.find_child("ControlsPanel", true, false) as Control
    check(panel != null, "Controls panel is missing")
    if panel != null:
        var rect: Rect2 = panel.get_global_rect()
        print("CONTROLS_PANEL_RECT ", rect)
        check(rect.position.x >= -1.0 and rect.position.y >= -1.0, "Controls panel starts outside viewport")
        check(rect.end.x <= 1281.0 and rect.end.y <= 721.0, "Controls panel exceeds 1280x720: " + str(rect))

    game.menu._begin_rebinding("slide", 0)
    game.menu._assign_waiting_key(KEY_X)
    check_keys(game.control_bindings, "slide", [KEY_X], "menu rebind")
    check(has_physical_key("slide", KEY_X), "Live InputMap did not update for slide")
    check(game.controls_label.text.contains("X: Slide"), "HUD did not update for slide: " + game.controls_label.text)

    game.menu._begin_rebinding("slide", 0)
    game.menu._assign_waiting_key(KEY_S)
    check_keys(game.control_bindings, "slide", [KEY_X], "duplicate rebinding")
    check(game.menu._binding_status.text.contains("already assigned"), "Duplicate key was not rejected")

    game.menu._reset_controls()
    check_keys(game.control_bindings, "brake", [KEY_S, KEY_DOWN], "menu reset")
    check_keys(game.control_bindings, "slide", [KEY_SPACE], "menu reset")
    check(has_physical_key("slide", KEY_SPACE), "InputMap did not restore Space")

    Input.action_press(&"slide")
    game.show_track_menu()
    check(not Input.is_action_pressed(&"slide"), "Menu transition left slide pressed")
    print("CONTROL_MENU_OK")


func _run() -> void:
    DirAccess.make_dir_recursive_absolute("/tmp/basic-racer-control-tests")
    verify_migration()
    await verify_menu()
    print("CONTROL_BINDINGS_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
