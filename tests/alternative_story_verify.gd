extends SceneTree

var failures: Array[String] = []
var game: Node3D
var completion_counter: Array[int] = [0]
var save_path: String


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("ALTERNATIVE_STORY_CHECK_FAILED ", message)


func process_frames(count: int) -> void:
    for index in range(count):
        await process_frame


func check_control_rect(control: Control, label: String) -> void:
    check(control != null, label + " is missing")
    if control == null:
        return
    var rect: Rect2 = control.get_global_rect()
    print(label, rect)
    check(rect.position.x >= -1.0 and rect.position.y >= -1.0, label + " starts outside the viewport")
    check(rect.end.x <= 1281.0 and rect.end.y <= 721.0, label + " exceeds 1280x720")


func saved_story_visibility() -> bool:
    var saved: ControlBindings = ControlBindings.new()
    saved.save_path = save_path
    saved.load_from_disk()
    return saved.is_alternative_story_visible()


func set_story_checkbox(value: bool) -> void:
    var checkbox: CheckBox = game.menu.find_child(
        "AlternativeStoryVisibilityCheckbox", true, false
    ) as CheckBox
    check(checkbox != null, "Alternative-story checkbox is missing")
    if checkbox == null:
        return
    checkbox.button_pressed = value
    await process_frames(2)


func _on_story_completed() -> void:
    completion_counter[0] += 1


func check_alternative_character(story: StoryMode, context: String) -> void:
    var portrait: TextureRect = story.get_alternative_portrait()
    var original_preview: DriverPreview = story.get_character_preview()
    check(portrait != null and portrait.is_visible_in_tree(),
        context + ": alternative image portrait is not visible")
    if portrait != null:
        check(portrait.texture == StoryMode.ALTERNATIVE_CHARACTER,
            context + ": alternative portrait uses the wrong texture")
    check(original_preview != null and not original_preview.is_visible_in_tree(),
        context + ": original 3D character leaked into the alternative story")
    if original_preview != null:
        check(original_preview.get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_DISABLED,
            context + ": hidden original 3D character kept rendering")
    check(story._character_tag.text == "MINA  •  RACING DRIVER",
        context + ": alternative character label is wrong")


func _run() -> void:
    save_path = "/tmp/basic-racer-alternative-story-%d.cfg" % OS.get_process_id()
    game = (load("res://main.tscn") as PackedScene).instantiate()
    var bindings: ControlBindings = ControlBindings.new()
    bindings.save_path = save_path
    bindings.reset_defaults()
    bindings.save_to_disk()
    game.control_bindings = bindings
    root.add_child(game)
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    game.menu._story_page.completed.connect(_on_story_completed)
    await process_frames(3)

    var story_button: Button = game.menu.find_child("StoryModeButton", true, false) as Button
    var alternative_button: Button = game.menu.find_child("AlternativeStoryButton", true, false) as Button
    var racing_button: Button = game.menu.find_child("RacingModeButton", true, false) as Button
    check(story_button != null and story_button.visible, "Original Story Mode button is not available")
    check(alternative_button != null and not alternative_button.visible,
        "Alternative Story button should be hidden by default")
    check(racing_button != null and racing_button.visible, "Racing Mode button is not available")
    check(not game.control_bindings.is_alternative_story_visible(),
        "Alternative-story preference should default to false")

    game.menu._mode_page.alternative_story_selected.emit()
    await process_frames(2)
    check(game.menu._active_page == TrackMenu.MenuPage.MODE,
        "Hidden Alternative Story button opened the story page")

    # Complete the original story first to prove that both rewards retain
    # independent session state when the variants are switched.
    game.menu._mode_page.story_selected.emit()
    await process_frames(2)
    var story: StoryMode = game.menu._story_page
    check(story.get_story_variant() == StoryMode.StoryVariant.ORIGINAL,
        "Original story button selected the wrong variant")
    check(story.get_character_preview().is_visible_in_tree()
        and not story.get_alternative_portrait().is_visible_in_tree(),
        "Original story did not retain its animated character instead of the alternative portrait")
    for step in range(StoryMode.SCENES.size() + 1):
        if story.is_reward_visible():
            break
        story.advance()
        await process_frame
    check(story.is_reward_visible() and story._continue_button.text == "Race Alpine Ring",
        "Original story no longer reaches its Alpine Ring reward")
    check(completion_counter[0] == 1, "Original story completion did not fire exactly once")
    check(story_button.text.contains("Alpine Ring ready"), "Original completion was not retained")
    story._back_button.pressed.emit()
    await process_frames(2)

    game.menu._mode_page.controls_selected.emit()
    await process_frames(2)
    var checkbox: CheckBox = game.menu.find_child(
        "AlternativeStoryVisibilityCheckbox", true, false
    ) as CheckBox
    check(checkbox != null and not checkbox.button_pressed,
        "Controls checkbox is missing or not hidden by default")
    check_control_rect(game.menu.find_child("ControlsPanel", true, false) as Control,
        "ALTERNATIVE_CONTROLS_PANEL_RECT ")

    await set_story_checkbox(true)
    check(game.control_bindings.is_alternative_story_visible(),
        "Checkbox did not enable the alternative-story preference")
    check(alternative_button.visible, "Checkbox did not reveal the Alternative Story button")
    check(saved_story_visibility(), "Enabled alternative-story preference was not saved")
    game.menu._back_controls_button.pressed.emit()
    await process_frames(3)

    var mode_panel: Control = game.menu.find_child("ModePanel", true, false) as Control
    check(game.menu._active_page == TrackMenu.MenuPage.MODE, "Controls did not return to modes")
    check(alternative_button.is_visible_in_tree(), "Revealed Alternative Story button is not visible in the mode menu")
    check_control_rect(mode_panel, "ALTERNATIVE_MODE_PANEL_RECT ")
    check_control_rect(story_button, "ALTERNATIVE_ORIGINAL_BUTTON_RECT ")
    check_control_rect(alternative_button, "ALTERNATIVE_STORY_BUTTON_RECT ")
    check_control_rect(racing_button, "ALTERNATIVE_RACING_BUTTON_RECT ")
    if story_button != null and alternative_button != null and racing_button != null:
        check(story_button.get_global_rect().end.x <= alternative_button.get_global_rect().position.x + 1.0,
            "Original and alternative story buttons overlap")
        check(alternative_button.get_global_rect().end.x <= racing_button.get_global_rect().position.x + 1.0,
            "Alternative story and racing buttons overlap")

    game.menu._mode_page.alternative_story_selected.emit()
    await process_frames(3)
    story = game.menu._story_page
    check(game.menu._active_page == TrackMenu.MenuPage.STORY,
        "Visible Alternative Story button did not open the story page")
    check(story.get_story_variant() == StoryMode.StoryVariant.ALTERNATIVE,
        "Alternative Story button selected the wrong variant")
    check(story.get_current_index() == 0 and story._backdrop.scene_id == "garage",
        "Alternative story did not begin at its garage line")
    check(story._title_label.text.contains("ALTERNATIVE STORY"),
        "Alternative story title is missing")
    check(story._text_label.text.contains("stopwatch"),
        "Alternative story did not use its own opening dialogue")
    check_alternative_character(story, "Alternative opening")
    var portrait_image: Image = StoryMode.ALTERNATIVE_CHARACTER.get_image()
    check(portrait_image != null and portrait_image.detect_alpha() != Image.ALPHA_NONE,
        "Alternative character texture lost its transparent background")
    check_control_rect(story.get_alternative_portrait(), "ALTERNATIVE_CHARACTER_RECT ")
    check(completion_counter[0] == 1, "Opening the alternative story fired a completion")
    check(story_button.text.contains("Alpine Ring ready"),
        "Alternative story reset the original story completion")

    var expected_scenes: Array[String] = ["garage", "garage", "canyon", "canyon", "canyon_start"]
    check(StoryMode.ALTERNATIVE_SCENES.size() == expected_scenes.size(),
        "Alternative story scene count changed unexpectedly")
    var actual_scenes: Array[String] = []
    for step in range(StoryMode.ALTERNATIVE_SCENES.size()):
        check_alternative_character(story, "Alternative step %d" % (step + 1))
        actual_scenes.append(story._backdrop.scene_id)
        if step < StoryMode.ALTERNATIVE_SCENES.size():
            check(str(StoryMode.ALTERNATIVE_SCENES[step].scene) == expected_scenes[step],
                "Unexpected alternative story scene at index %d" % step)
        story.advance()
        await process_frame
    check(actual_scenes == expected_scenes,
        "Alternative story did not present its exact garage/canyon sequence")
    check(story.is_reward_visible() and story._backdrop.scene_id == "canyon_start",
        "Alternative story did not reach its canyon reward")
    check_alternative_character(story, "Alternative reward")
    check(story._continue_button.text == "Race Canyon Sprint",
        "Alternative story reward does not offer Canyon Sprint")
    check(alternative_button.text.contains("Canyon challenge ready"),
        "Alternative story completion was not retained in the mode menu")
    check(story_button.text.contains("Alpine Ring ready"),
        "Alternative completion replaced the original completion")
    check(completion_counter[0] == 2, "Alternative story completion did not fire exactly once")

    story._replay_button.pressed.emit()
    await process_frames(2)
    check(story.get_story_variant() == StoryMode.StoryVariant.ALTERNATIVE
        and not story.is_reward_visible() and story.get_current_index() == 0,
        "Alternative Replay button did not restart its own story")
    check_alternative_character(story, "Alternative replay")
    check(completion_counter[0] == 2, "Alternative Replay fired another completion")
    story._back_button.pressed.emit()
    await process_frames(2)
    game.menu._mode_page.story_selected.emit()
    await process_frames(2)
    check(story.get_story_variant() == StoryMode.StoryVariant.ORIGINAL
        and story.is_reward_visible() and story._continue_button.text == "Race Alpine Ring",
        "Alternative Replay damaged the original story's completed state")
    check(story.get_character_preview().is_visible_in_tree()
        and not story.get_alternative_portrait().is_visible_in_tree(),
        "Switching back did not restore the original animated character")
    check(story.get_character_preview().get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_ALWAYS,
        "Switching back left the original 3D preview disabled")
    check(story._character_tag.text == "MINA  •  WAITRESS",
        "Switching back did not restore the original character label")
    check(completion_counter[0] == 2, "Switching during alternative Replay fired a completion")
    story._back_button.pressed.emit()
    await process_frames(2)
    game.menu._mode_page.alternative_story_selected.emit()
    await process_frames(2)
    check(story.is_reward_visible() and story._continue_button.text == "Race Canyon Sprint",
        "Completed alternative story did not reopen at its reward after Replay")
    check_alternative_character(story, "Reopened alternative reward")
    check(completion_counter[0] == 2, "Reopening the alternative reward fired completion again")
    story.advance()
    await process_frames(3)
    check(game.race_active and game.current_track_type == RaceTrack.TrackType.CANYON,
        "Alternative story reward did not start Canyon Sprint")
    check(not game.menu.visible and game.hud_layer.visible,
        "Alternative story-to-race transition left the wrong UI visible")
    check(not story.get_alternative_portrait().is_visible_in_tree()
        and story.get_character_preview().get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_DISABLED,
        "Alternative character remained visible or rendering during the race")

    game.show_mode_menu()
    await process_frames(2)
    game.menu._mode_page.story_selected.emit()
    await process_frames(2)
    check(story.get_story_variant() == StoryMode.StoryVariant.ORIGINAL
        and story.is_reward_visible() and story._continue_button.text == "Race Alpine Ring",
        "Original story lost its independent reward after the alternative race")
    check(completion_counter[0] == 2, "Original reward fired another completion")
    story._back_button.pressed.emit()
    await process_frames(2)
    game.menu._mode_page.alternative_story_selected.emit()
    await process_frames(2)
    check(story.get_story_variant() == StoryMode.StoryVariant.ALTERNATIVE
        and story.is_reward_visible() and story._continue_button.text == "Race Canyon Sprint",
        "Alternative story lost its independent reward after switching variants")
    check(completion_counter[0] == 2, "Alternative reward fired another completion")
    story._back_button.pressed.emit()
    await process_frames(2)

    game.menu._mode_page.controls_selected.emit()
    await process_frames(2)
    await set_story_checkbox(false)
    check(not game.control_bindings.is_alternative_story_visible(),
        "Checkbox did not disable the alternative-story preference")
    check(not alternative_button.visible and not saved_story_visibility(),
        "Disabled alternative-story preference was not hidden and saved")
    game.menu._back_controls_button.pressed.emit()
    await process_frames(3)
    check(not alternative_button.is_visible_in_tree(), "Alternative Story button remained visible")
    check(story_button.is_visible_in_tree() and racing_button.is_visible_in_tree(),
        "Hiding the alternative story removed an original mode choice")
    check_control_rect(mode_panel, "HIDDEN_ALTERNATIVE_MODE_PANEL_RECT ")
    game.menu._mode_page.alternative_story_selected.emit()
    await process_frames(2)
    check(game.menu._active_page == TrackMenu.MenuPage.MODE,
        "Re-hidden Alternative Story button opened the story page")

    game.menu._mode_page.controls_selected.emit()
    await process_frames(2)
    await set_story_checkbox(true)
    var reset_button: Button = game.menu.find_child("ResetControlsButton", true, false) as Button
    check(reset_button != null, "Reset Controls button is missing")
    if reset_button != null:
        reset_button.pressed.emit()
    await process_frames(2)
    check(not game.control_bindings.is_alternative_story_visible()
        and not checkbox.button_pressed and not alternative_button.visible,
        "Reset defaults did not hide the alternative story")
    check(not saved_story_visibility(), "Reset defaults did not save the hidden preference")
    check(game.control_bindings.get_keys("brake") == [KEY_S, KEY_DOWN, KEY_SPACE],
        "Reset defaults changed the standard brake bindings")
    game.menu._back_controls_button.pressed.emit()
    await process_frames(2)

    # Enable once more and recreate the complete game to verify that the
    # preference, rather than only the current button state, persists.
    game.menu._mode_page.controls_selected.emit()
    await process_frames(2)
    await set_story_checkbox(true)
    game.menu._back_controls_button.pressed.emit()
    await process_frames(2)
    check(saved_story_visibility(), "Could not save the restart-test preference")
    game.queue_free()
    await process_frames(2)

    game = (load("res://main.tscn") as PackedScene).instantiate()
    var restarted_bindings: ControlBindings = ControlBindings.new()
    restarted_bindings.save_path = save_path
    restarted_bindings.load_from_disk()
    game.control_bindings = restarted_bindings
    root.add_child(game)
    var restarted_transient: BestTimes = BestTimes.new("", false)
    game.best_times = restarted_transient
    game.menu.best_times = restarted_transient
    game.menu.refresh_best_times()
    await process_frames(3)
    alternative_button = game.menu.find_child("AlternativeStoryButton", true, false) as Button
    story_button = game.menu.find_child("StoryModeButton", true, false) as Button
    mode_panel = game.menu.find_child("ModePanel", true, false) as Control
    check(game.control_bindings.is_alternative_story_visible(),
        "Game restart did not load the alternative-story preference")
    check(alternative_button != null and alternative_button.is_visible_in_tree(),
        "Game restart did not reveal the saved Alternative Story button")
    check(alternative_button != null and not alternative_button.text.contains("ready"),
        "Session-only alternative completion leaked into a new game")
    check(story_button != null and not story_button.text.contains("Alpine Ring ready"),
        "Session-only original completion leaked into a new game")
    game.menu._mode_page.story_selected.emit()
    await process_frames(2)
    var restarted_story: StoryMode = game.menu._story_page
    check(restarted_story.get_story_variant() == StoryMode.StoryVariant.ORIGINAL
        and restarted_story.get_current_index() == 0 and not restarted_story.is_reward_visible(),
        "A fresh game did not reopen the original story at line one")
    restarted_story._back_button.pressed.emit()
    await process_frames(2)
    game.menu._mode_page.alternative_story_selected.emit()
    await process_frames(2)
    check(restarted_story.get_story_variant() == StoryMode.StoryVariant.ALTERNATIVE
        and restarted_story.get_current_index() == 0 and not restarted_story.is_reward_visible(),
        "A fresh game did not reopen the alternative story at line one")
    check_alternative_character(restarted_story, "Restarted alternative story")
    restarted_story._back_button.pressed.emit()
    await process_frames(2)
    check_control_rect(mode_panel, "RESTARTED_ALTERNATIVE_MODE_PANEL_RECT ")
    for track_type in range(RaceTrack.TRACK_COUNT):
        check(restarted_transient.get_times(track_type).is_empty(),
            "Story navigation wrote a best time")

    game.control_bindings.set_alternative_story_visible(false)
    game.control_bindings.save_to_disk()
    print("ALTERNATIVE_STORY_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    DirAccess.remove_absolute(save_path)
    quit(0 if failures.is_empty() else 1)
