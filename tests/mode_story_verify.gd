extends SceneTree

var failures: Array[String] = []
var game: Node3D
var transient: BestTimes
var completion_counter: Array[int] = [0]


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("MODE_STORY_CHECK_FAILED ", message)


func key_event(key: int, echo: bool = false) -> InputEventKey:
    var event: InputEventKey = InputEventKey.new()
    event.physical_keycode = key
    event.pressed = true
    event.echo = echo
    return event


func process_frames(count: int) -> void:
    for index in range(count):
        await process_frame


func send_key(key: int) -> void:
    var press: InputEventKey = InputEventKey.new()
    press.keycode = key
    press.physical_keycode = key
    press.pressed = true
    Input.parse_input_event(press)
    await process_frames(2)
    var release: InputEventKey = InputEventKey.new()
    release.keycode = key
    release.physical_keycode = key
    release.pressed = false
    Input.parse_input_event(release)
    await process_frames(2)


func has_physical_key(action: String, key: int) -> bool:
    for event in InputMap.action_get_events(action):
        var key_event: InputEventKey = event as InputEventKey
        if key_event != null and key_event.physical_keycode == key:
            return true
    return false


func check_rect(rect: Rect2, label: String) -> void:
    print(label, rect)
    check(rect.position.x >= -1.0 and rect.position.y >= -1.0, label + " starts outside the viewport")
    check(rect.end.x <= 1281.0 and rect.end.y <= 721.0, label + " exceeds 1280x720")


func _on_story_completed() -> void:
    completion_counter[0] += 1


func _run() -> void:
    game = (load("res://main.tscn") as PackedScene).instantiate()
    root.add_child(game)
    transient = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    await process_frames(3)

    check(game.menu.visible, "Startup did not show the menu shell")
    check(game.menu._active_page == TrackMenu.MenuPage.MODE, "Startup did not select the mode page")
    check(game.menu._mode_page.visible, "Mode page is not visible at startup")
    check(not game.menu._race_center.visible and not game.menu._story_page.visible, "Startup exposed the wrong page")
    check(not game.race_active and not game.car.is_physics_processing(), "Racing began behind the mode menu")
    check(not game.hud_layer.visible, "Race HUD is visible behind the mode menu")
    check(game.menu.find_child("StoryModeButton", true, false) != null, "Story Mode button is missing")
    check(game.menu.find_child("RacingModeButton", true, false) != null, "Racing Mode button is missing")
    check(game.menu.find_child("ModeControlsButton", true, false) != null, "Mode Controls button is missing")
    var mode_panel: Control = game.menu.find_child("ModePanel", true, false) as Control
    if mode_panel != null:
        check_rect(mode_panel.get_global_rect(), "MODE_PANEL_RECT ")
    var story_button: Button = game.menu.find_child("StoryModeButton", true, false) as Button
    check(root.gui_get_focus_owner() == story_button, "Story Mode did not receive initial keyboard focus")

    game.menu._mode_page.racing_selected.emit()
    await process_frames(2)
    check(game.menu._active_page == TrackMenu.MenuPage.RACE, "Racing Mode did not open the racing page")
    check(game.menu._race_center.visible and not game.menu._mode_page.visible, "Racing page visibility is wrong")
    game.menu._mode_select_button.pressed.emit()
    await process_frames(2)
    check(game.menu._active_page == TrackMenu.MenuPage.MODE, "Modes button did not return to mode selection")

    game.menu._story_page.completed.connect(_on_story_completed)
    await send_key(KEY_ENTER)
    var story: StoryMode = game.menu._story_page
    check(game.menu._active_page == TrackMenu.MenuPage.STORY, "Story Mode did not open the story page")
    check(story.visible and not game.menu._mode_page.visible and not game.menu._race_center.visible, "Story page visibility is wrong")
    check(not game.race_active and not game.car.is_physics_processing(), "Car physics remained active in the visual novel")
    check(not game.hud_layer.visible, "Race HUD remained visible in the visual novel")
    check(story.get_current_index() == 0 and not story.is_reward_visible(), "Story did not begin at the first line")
    check(story._backdrop.scene_id == "garage", "Story did not begin in the garage scene")
    check(not story._text_label.text.is_empty(), "First dialogue line is empty")

    var preview: DriverPreview = story.get_character_preview()
    check(preview != null and preview.is_visible_in_tree(), "Story character preview is missing")
    if preview != null:
        check(preview.get_preview_viewport().own_world_3d, "Story character does not use an independent 3D viewport")
        check(preview.find_child("WaitressModel", true, false) != null, "Story character model is missing")
        check(preview.get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_ALWAYS, "Story character preview is not active")
        check_rect(preview.get_global_rect(), "STORY_CHARACTER_RECT ")
    var dialogue: Control = story.find_child("DialoguePanel", true, false) as Control
    if dialogue != null:
        check_rect(dialogue.get_global_rect(), "DIALOGUE_PANEL_RECT ")

    await send_key(KEY_ENTER)
    check(story.get_current_index() == 1, "Default Enter did not advance Continue exactly once")
    story.replay()
    await process_frame
    check(story.get_current_index() == 0, "Could not reset the story after the real Enter-key check")

    var seen_alpine: bool = false
    var seen_start: bool = false
    for step in range(StoryMode.SCENES.size()):
        seen_alpine = seen_alpine or story._backdrop.scene_id == "alpine"
        seen_start = seen_start or story._backdrop.scene_id == "start"
        story.advance()
        await process_frame
    check(seen_alpine and seen_start, "Story did not present all illustrated scenes")
    check(story.is_reward_visible() and story.is_completed(), "Story did not reach its Alpine reward")
    check(completion_counter[0] == 1, "Story completion did not fire exactly once")
    check(story._continue_button.text == "Race Alpine Ring", "Story reward does not offer Alpine Ring")
    check(story._replay_button.visible, "Story reward does not offer replay")
    check(story_button.text.contains("Alpine Ring ready"), "Mode menu did not retain story completion")
    for track_type in range(RaceTrack.TRACK_COUNT):
        check(transient.get_times(track_type).is_empty(), "Story completion wrote a best time")

    story._replay_button.grab_focus()
    await send_key(KEY_ENTER)
    check(not story.is_reward_visible() and story.get_current_index() == 0, "Focused Replay button did not work exactly once")
    while not story.is_reward_visible():
        story.advance()
        await process_frame
    check(completion_counter[0] == 1, "Replay fired story completion a second time")

    story.advance()
    await process_frames(3)
    check(game.race_active, "Story reward did not start a race")
    check(game.current_track_type == RaceTrack.TrackType.ALPINE, "Story reward started the wrong track")
    check(not game.menu.visible and game.hud_layer.visible, "Story-to-race transition left the wrong UI visible")
    check(game.car.is_physics_processing(), "Car physics did not resume for the story race")
    if preview != null:
        check(preview.get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_DISABLED, "Story character kept rendering during the race")
    var lap_before: int = game.lap
    story.advance()
    check(game.lap == lap_before and completion_counter[0] == 1, "Hidden story page accepted another advance")

    game.show_mode_menu()
    await process_frames(2)
    check(game.menu._active_page == TrackMenu.MenuPage.MODE, "Could not return to modes after the story race")
    game.menu._mode_page.story_selected.emit()
    await process_frames(2)
    check(story.is_reward_visible(), "Completed story did not reopen at its Alpine reward")
    story._back_button.grab_focus()
    await send_key(KEY_ENTER)
    check(game.menu._active_page == TrackMenu.MenuPage.MODE, "Focused Story Back button did not return to modes")

    game.menu._mode_page.controls_selected.emit()
    await process_frames(2)
    check(game.menu._active_page == TrackMenu.MenuPage.CONTROLS, "Mode Controls did not open shared controls")
    check(game.menu._back_controls_button.text == "Back to modes", "Mode Controls return destination is wrong")
    check(game.menu.find_child("Binding_advance_dialogue_0", true, false) != null, "Advance dialogue rebinding button is missing")
    game.menu._begin_rebinding("advance_dialogue", 0)
    game.menu._assign_waiting_key(KEY_X)
    await process_frame
    check(game.control_bindings.get_keys("advance_dialogue") == [KEY_X], "Advance dialogue key was not remapped")
    check(has_physical_key("advance_dialogue", KEY_X), "Live InputMap did not update Advance dialogue")
    check(story._key_hint.text.contains("X"), "Story key hint did not update after rebinding")
    var saved: ControlBindings = ControlBindings.new()
    saved.load_from_disk()
    check(saved.get_keys("advance_dialogue") == [KEY_X], "Advance dialogue rebinding did not persist")

    game.menu._begin_rebinding("advance_dialogue", 0)
    game.menu._assign_waiting_key(KEY_S)
    check(game.control_bindings.get_keys("advance_dialogue") == [KEY_X], "Duplicate Advance key replaced the valid binding")
    check(game.menu._binding_status.text.contains("already assigned"), "Duplicate Advance key was not rejected")
    game.menu._back_controls_button.pressed.emit()
    await process_frames(2)
    check(game.menu._active_page == TrackMenu.MenuPage.MODE, "Controls Back button did not return to modes")

    game.menu._mode_page.story_selected.emit()
    await process_frames(2)
    story.replay()
    await process_frame
    var index_before: int = story.get_current_index()
    game.menu._input(key_event(KEY_X))
    await process_frame
    check(story.get_current_index() == index_before + 1, "Remapped Advance key did not advance exactly one line")
    index_before = story.get_current_index()
    game.menu._input(key_event(KEY_X, true))
    check(story.get_current_index() == index_before, "Key echo advanced the story more than once")
    game.menu._input(key_event(KEY_2))
    check(game.menu._active_page == TrackMenu.MenuPage.STORY and not game.race_active, "Racing shortcut leaked into the story page")
    game.menu._input(key_event(KEY_ESCAPE))
    await process_frames(2)
    check(game.menu._active_page == TrackMenu.MenuPage.MODE, "Escape did not leave the story page")
    if preview != null:
        check(preview.get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_DISABLED, "Story character remained active after leaving")

    game.menu._mode_page.racing_selected.emit()
    await process_frames(2)
    check(game.menu._active_page == TrackMenu.MenuPage.RACE, "Racing Mode did not remain available after Story Mode")
    for track_type in range(RaceTrack.TRACK_COUNT):
        check(transient.get_times(track_type).is_empty(), "Story/mode navigation wrote a best time")

    print("MODE_STORY_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
