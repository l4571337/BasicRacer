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
    check_keys(defaults, "brake", [KEY_S, KEY_DOWN, KEY_SPACE], "fresh defaults")
    check_keys(defaults, "slide", [], "fresh defaults")
    check_keys(defaults, "advance_dialogue", [KEY_ENTER], "fresh defaults")
    check(not ControlBindings.ACTIONS.has("slide") and not ControlBindings.EDITABLE_ACTIONS.has("slide"), "Removed Slide action is still editable")
    check(ControlBindings.ACTIONS.has("advance_dialogue") and ControlBindings.EDITABLE_ACTIONS.has("advance_dialogue"), "Advance dialogue is not editable")

    var legacy_default: ControlBindings = load_values(
        "/tmp/basic-racer-control-tests/control-legacy-default.cfg",
        {"brake": [KEY_S, KEY_DOWN, KEY_SPACE]}
    )
    check_keys(legacy_default, "brake", [KEY_S, KEY_DOWN, KEY_SPACE], "legacy default")

    var previous_default: ControlBindings = load_values(
        "/tmp/basic-racer-control-tests/control-previous-default.cfg",
        {"brake": [KEY_S, KEY_DOWN], "slide": [KEY_SPACE]}
    )
    check_keys(previous_default, "brake", [KEY_S, KEY_DOWN, KEY_SPACE], "previous default")
    check_keys(previous_default, "slide", [], "previous default")

    var custom_values: Dictionary = {
        "accelerate": [KEY_I, KEY_UP],
        "brake": [KEY_K, KEY_J, KEY_X],
        "steer_left": [KEY_A, KEY_LEFT],
        "steer_right": [KEY_D, KEY_RIGHT],
        "reset": [KEY_T],
    }
    var custom: ControlBindings = load_values("/tmp/basic-racer-control-tests/control-legacy-custom.cfg", custom_values)
    check_keys(custom, "accelerate", [KEY_I, KEY_UP], "legacy custom")
    check_keys(custom, "brake", [KEY_K, KEY_J, KEY_X], "legacy custom")
    check_keys(custom, "reset", [KEY_T], "legacy custom")

    var previous_values: Dictionary = custom_values.duplicate(true)
    previous_values["brake"] = [KEY_K, KEY_J]
    previous_values["slide"] = [KEY_X]
    var previous_custom: ControlBindings = load_values("/tmp/basic-racer-control-tests/control-previous-custom.cfg", previous_values)
    check_keys(previous_custom, "accelerate", [KEY_I, KEY_UP], "previous custom")
    check_keys(previous_custom, "brake", [KEY_K, KEY_J, KEY_X], "previous custom")
    check_keys(previous_custom, "reset", [KEY_T], "previous custom")
    check_keys(previous_custom, "slide", [], "previous custom")

    var roundtrip_path: String = "/tmp/basic-racer-control-tests/control-new-roundtrip.cfg"
    previous_custom.save_path = roundtrip_path
    check(previous_custom.save_to_disk() == OK, "New-format save failed")
    var saved_config: ConfigFile = ConfigFile.new()
    check(saved_config.load(roundtrip_path) == OK, "New-format config could not be read")
    check(not saved_config.has_section_key("bindings", "slide"), "New-format save retained the removed Slide action")
    check(saved_config.has_section_key("bindings", "advance_dialogue"), "New-format save omitted Advance dialogue")
    var roundtrip: ControlBindings = ControlBindings.new()
    roundtrip.save_path = roundtrip_path
    roundtrip.load_from_disk()
    check_keys(roundtrip, "accelerate", [KEY_I, KEY_UP], "new roundtrip")
    check_keys(roundtrip, "brake", [KEY_K, KEY_J, KEY_X], "new roundtrip")
    check_keys(roundtrip, "reset", [KEY_T], "new roundtrip")
    check_keys(roundtrip, "advance_dialogue", [KEY_ENTER], "new roundtrip")

    var malformed: ControlBindings = load_values(
        "/tmp/basic-racer-control-tests/control-malformed.cfg",
        {"accelerate": [KEY_I, KEY_UP], "brake": ["bad", KEY_J], "slide": [KEY_X]}
    )
    check_keys(malformed, "brake", [KEY_S, KEY_DOWN, KEY_SPACE], "malformed previous format")
    check_keys(malformed, "accelerate", [KEY_I, KEY_UP], "malformed previous format")

    var duplicate: ControlBindings = load_values(
        "/tmp/basic-racer-control-tests/control-duplicate.cfg",
        {"accelerate": [KEY_I, KEY_UP], "brake": [KEY_S, KEY_DOWN], "slide": [KEY_S]}
    )
    check_keys(duplicate, "accelerate", [KEY_W, KEY_UP], "duplicate fallback")
    check_keys(duplicate, "brake", [KEY_S, KEY_DOWN, KEY_SPACE], "duplicate fallback")
    check_keys(duplicate, "slide", [], "duplicate fallback")

    var enter_conflict: ControlBindings = load_values(
        "/tmp/basic-racer-control-tests/control-enter-conflict.cfg",
        {
            "accelerate": [KEY_ENTER, KEY_UP],
            "brake": [KEY_K, KEY_J, KEY_X],
            "steer_left": [KEY_A, KEY_LEFT],
            "steer_right": [KEY_D, KEY_RIGHT],
            "reset": [KEY_T],
        }
    )
    check_keys(enter_conflict, "accelerate", [KEY_ENTER, KEY_UP], "Advance fallback preserved existing keys")
    check_keys(enter_conflict, "brake", [KEY_K, KEY_J, KEY_X], "Advance fallback preserved existing keys")
    check_keys(enter_conflict, "reset", [KEY_T], "Advance fallback preserved existing keys")
    check_keys(enter_conflict, "advance_dialogue", [KEY_E], "Advance fallback selected a free key")

    var malformed_advance: ControlBindings = load_values(
        "/tmp/basic-racer-control-tests/control-malformed-advance.cfg",
        {
            "accelerate": [KEY_ENTER, KEY_UP],
            "brake": [KEY_K, KEY_J, KEY_X],
            "steer_left": [KEY_A, KEY_LEFT],
            "steer_right": [KEY_D, KEY_RIGHT],
            "reset": [KEY_T],
            "advance_dialogue": ["bad"],
        }
    )
    check_keys(malformed_advance, "accelerate", [KEY_ENTER, KEY_UP], "Malformed Advance preserved existing keys")
    check_keys(malformed_advance, "brake", [KEY_K, KEY_J, KEY_X], "Malformed Advance preserved existing keys")
    check_keys(malformed_advance, "reset", [KEY_T], "Malformed Advance preserved existing keys")
    check_keys(malformed_advance, "advance_dialogue", [KEY_E], "Malformed Advance selected a free fallback")
    print("CONTROL_MIGRATION_OK cases=10")


func verify_menu() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    await process_frame
    await process_frame
    game.show_mode_menu()
    game.menu._show_controls_page()
    await process_frame
    await process_frame

    check(game.menu.find_child("Binding_brake_0", true, false) != null, "Brake slot zero is missing")
    check(game.menu.find_child("Binding_brake_1", true, false) != null, "Brake slot one is missing")
    check(game.menu.find_child("Binding_brake_2", true, false) != null, "Brake slot two is missing")
    check(game.menu.find_child("Binding_advance_dialogue_0", true, false) != null, "Advance dialogue button is missing")
    check(game.menu.find_child("Binding_slide_0", true, false) == null, "Removed Slide button still exists")
    check(game.menu._back_controls_button.text == "Back to modes", "Controls did not retain the mode-page return destination")
    check(not InputMap.has_action(&"slide"), "Removed Slide InputMap action still exists")
    check(game.find_child("DriftLabel", true, false) == null, "Removed drift HUD label still exists")
    check(game.air_label != null and game.air_label.text == "AIR!", "Air HUD label is missing")
    check(not game.controls_label.text.contains("Slide"), "HUD still advertises sliding: " + game.controls_label.text)
    var panel: Control = game.menu.find_child("ControlsPanel", true, false) as Control
    check(panel != null, "Controls panel is missing")
    if panel != null:
        var rect: Rect2 = panel.get_global_rect()
        print("CONTROLS_PANEL_RECT ", rect)
        check(rect.position.x >= -1.0 and rect.position.y >= -1.0, "Controls panel starts outside viewport")
        check(rect.end.x <= 1281.0 and rect.end.y <= 721.0, "Controls panel exceeds 1280x720: " + str(rect))

    game.menu._begin_rebinding("brake", 2)
    game.menu._assign_waiting_key(KEY_X)
    check_keys(game.control_bindings, "brake", [KEY_S, KEY_DOWN, KEY_X], "menu rebind")
    check(has_physical_key("brake", KEY_X), "Live InputMap did not update for brake")
    check(game.controls_label.text.contains("X: Brake"), "HUD did not update for brake: " + game.controls_label.text)

    game.menu._begin_rebinding("brake", 2)
    game.menu._assign_waiting_key(KEY_S)
    check_keys(game.control_bindings, "brake", [KEY_S, KEY_DOWN, KEY_X], "duplicate rebinding")
    check(game.menu._binding_status.text.contains("already assigned"), "Duplicate key was not rejected")

    game.menu._reset_controls()
    check_keys(game.control_bindings, "brake", [KEY_S, KEY_DOWN, KEY_SPACE], "menu reset")
    check_keys(game.control_bindings, "advance_dialogue", [KEY_ENTER], "menu reset")
    check(has_physical_key("brake", KEY_SPACE), "InputMap did not restore Space as a brake key")
    check(has_physical_key("advance_dialogue", KEY_ENTER), "InputMap did not restore Advance dialogue")
    check(not InputMap.has_action(&"slide"), "Menu reset recreated the Slide action")

    Input.action_press(&"brake")
    game.show_track_menu()
    check(not Input.is_action_pressed(&"brake"), "Menu transition left brake pressed")
    print("CONTROL_MENU_OK")


func _run() -> void:
    DirAccess.make_dir_recursive_absolute("/tmp/basic-racer-control-tests")
    verify_migration()
    await verify_menu()
    print("CONTROL_BINDINGS_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
