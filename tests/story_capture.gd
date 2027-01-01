extends SceneTree

## Rendered Story Mode smoke capture. Run with a display, for example:
## godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/story_capture.gd
## STORY_CAPTURE_OUTPUT can override the default /tmp/story-captures directory.
## Controls are injected from OUTPUT/controls.cfg before startup, so direct runs
## never read or write the player's real Controls file. See tests/README.md for
## the fully isolated XDG command.

var game: Node3D
var failures: Array[String] = []
var output_dir: String = "/tmp/story-captures"


func _initialize() -> void:
    call_deferred("_run")


func check(condition: bool, message: String) -> void:
    if not condition:
        failures.append(message)
        printerr("STORY_CAPTURE_FAILED ", message)


func process_frames(count: int) -> void:
    for index in range(count):
        await process_frame


func capture(file_name: String) -> void:
    await RenderingServer.frame_post_draw
    var image: Image = root.get_texture().get_image()
    var path: String = output_dir.path_join(file_name)
    var error: Error = image.save_png(path)
    var story: StoryMode = game.menu._story_page
    var player: AnimationPlayer = story.get_character_preview().get_animation_player()
    var position: float = player.current_animation_position if player != null else -1.0
    print("CAPTURE ", path, " size=", image.get_size(), " error=", error,
        " index=", story.get_current_index(), " scene=", story._backdrop.scene_id,
        " animation_position=", position)
    check(error == OK, "Could not capture " + path)
    check(image.get_size() == Vector2i(1280, 720), "Capture is not 1280x720: " + file_name)


func capture_reach_closeup(preview: DriverPreview, skeleton: Skeleton3D) -> void:
    var camera: Camera3D = preview.get_preview_viewport().get_camera_3d()
    check(skeleton != null and camera != null, "Close-up skeleton or camera is missing")
    if skeleton == null or camera == null:
        return
    var head: int = skeleton.find_bone("J_Bip_C_Head")
    check(head >= 0, "Close-up head bone is missing")
    if head < 0:
        return
    var original_transform: Transform3D = camera.global_transform
    var original_fov: float = camera.fov
    var head_position: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(head).origin
    var target: Vector3 = head_position + Vector3(0.0, -0.20, 0.0)
    camera.global_position = target + Vector3(0.0, 0.02, -1.60)
    camera.look_at(target, Vector3.UP)
    camera.fov = 32.0
    await capture("02b-garage-reach-closeup.png")
    camera.global_transform = original_transform
    camera.fov = original_fov


func _run() -> void:
    output_dir = OS.get_environment("STORY_CAPTURE_OUTPUT")
    if output_dir.is_empty():
        output_dir = "/tmp/story-captures"
    DirAccess.make_dir_recursive_absolute(output_dir)

    var bindings: ControlBindings = ControlBindings.new()
    bindings.save_path = output_dir.path_join("controls.cfg")
    bindings.reset_defaults()
    bindings.save_to_disk()
    game = (load("res://main.tscn") as PackedScene).instantiate()
    game.control_bindings = bindings
    root.add_child(game)
    var transient: BestTimes = BestTimes.new("", false)
    game.best_times = transient
    game.menu.best_times = transient
    game.menu.refresh_best_times()
    await process_frames(5)

    game.menu.open_story()
    await process_frames(5)
    var story: StoryMode = game.menu._story_page
    var preview: DriverPreview = story.get_character_preview()
    var player: AnimationPlayer
    var skeleton: Skeleton3D
    if preview != null:
        player = preview.get_animation_player()
        skeleton = preview.get_skeleton()
    check(story.get_current_index() == 0 and story._backdrop.scene_id == "garage", "Story did not open at the garage")
    check(preview != null and player != null and skeleton != null, "Story animation hierarchy is missing")
    if preview == null or player == null or skeleton == null:
        print("STORY_CAPTURE_FAILURES ", failures.size())
        game.queue_free()
        await process_frame
        DirAccess.remove_absolute(output_dir.path_join("controls.cfg"))
        quit(1)
        return
    check(preview.get_pedestal() != null and not preview.get_pedestal().visible, "Story pedestal should be hidden")
    await capture("01-garage-start.png")

    await process_frames(180)
    await capture("02-garage-reach.png")
    await capture_reach_closeup(preview, skeleton)

    story.advance()
    await process_frames(3)
    check(story.get_current_index() == 1 and story._backdrop.scene_id == "garage", "Second garage line is missing")
    await capture("03-garage-line-two.png")

    story.advance()
    await process_frames(4)
    check(story._backdrop.scene_id == "alpine", "Alpine scene was not reached")
    check(player != null and player.current_animation_position == 0.0, "Alpine did not hold the standing pose")
    await capture("04-alpine.png")

    story.advance()
    story.advance()
    await process_frames(4)
    check(story._backdrop.scene_id == "start", "Start-gate scene was not reached")
    await capture("05-start.png")

    story.advance()
    await process_frames(4)
    check(story.is_reward_visible(), "Story reward was not reached")
    await capture("06-reward.png")

    game.menu.open_menu()
    await process_frames(5)
    var racing_preview: DriverPreview = game.menu._driver_preview
    check(racing_preview.model_scene == DriverPreview.WAITRESS_MODEL, "Racing menu no longer uses the approved static model")
    check(not racing_preview.story_animation_enabled, "Story animation leaked into the racing menu")
    check(racing_preview.get_pedestal() != null and racing_preview.get_pedestal().visible, "Racing pedestal is missing")
    await capture("07-racing-menu.png")

    game.show_mode_menu()
    await process_frames(4)
    game.menu._mode_page.controls_selected.emit()
    await process_frames(4)
    var story_checkbox: CheckBox = game.menu.find_child(
        "AlternativeStoryVisibilityCheckbox", true, false
    ) as CheckBox
    check(story_checkbox != null and not story_checkbox.button_pressed,
        "Alternative-story checkbox is missing or enabled by default")
    await capture("08-controls-alternative-hidden.png")
    if story_checkbox != null:
        story_checkbox.button_pressed = true
    await process_frames(4)
    check(game.control_bindings.is_alternative_story_visible(),
        "Capture checkbox did not enable the alternative story")
    await capture("09-controls-alternative-visible.png")
    game.menu._back_controls_button.pressed.emit()
    await process_frames(4)
    await capture("10-alternative-mode-menu.png")

    game.menu.open_alternative_story()
    await process_frames(5)
    story = game.menu._story_page
    check(story.get_story_variant() == StoryMode.StoryVariant.ALTERNATIVE,
        "Capture did not open the alternative story")
    check(story.get_alternative_portrait() != null and story.get_alternative_portrait().is_visible_in_tree(),
        "Alternative image portrait is missing from the rendered capture")
    check(not story.get_character_preview().is_visible_in_tree()
        and story.get_character_preview().get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_DISABLED,
        "Original 3D character leaked into the alternative capture")
    await capture("11-alternative-garage.png")
    story.advance()
    story.advance()
    await process_frames(4)
    check(story._backdrop.scene_id == "canyon", "Alternative canyon scene was not reached")
    await capture("12-alternative-canyon.png")
    story.advance()
    story.advance()
    await process_frames(4)
    check(story._backdrop.scene_id == "canyon_start", "Alternative canyon gate was not reached")
    await capture("13-alternative-canyon-start.png")
    story.advance()
    await process_frames(4)
    check(story.is_reward_visible() and story._continue_button.text == "Race Canyon Sprint",
        "Alternative Canyon Sprint reward was not reached")
    await capture("14-alternative-reward.png")
    story._back_button.pressed.emit()
    await process_frames(4)
    await capture("15-alternative-completed-menu.png")

    game.start_race(RaceTrack.TrackType.HANDLING)
    await process_frames(5)
    game.show_track_menu()
    await process_frames(5)
    var steering_slider: HSlider = game.menu.find_child(
        "HandlingSteeringSlider", true, false
    ) as HSlider
    var front_grip_slider: HSlider = game.menu.find_child(
        "HandlingFrontGripSlider", true, false
    ) as HSlider
    var rear_grip_slider: HSlider = game.menu.find_child(
        "HandlingRearGripSlider", true, false
    ) as HSlider
    var steering_panel: PanelContainer = game.menu.find_child(
        "HandlingSteeringPanel", true, false
    ) as PanelContainer
    check(steering_slider != null and steering_panel != null and steering_panel.is_visible_in_tree(),
        "Handling Lab steering panel is missing")
    if steering_slider != null:
        steering_slider.value = 40.0
    if front_grip_slider != null:
        front_grip_slider.value = 120.0
    if rear_grip_slider != null:
        rear_grip_slider.value = 80.0
    await process_frames(4)
    check(absf(game.car.get_handling_steering_degrees() - 40.0) < 0.001,
        "Capture slider did not apply the 40-degree test angle")
    check(is_equal_approx(game.car.get_front_grip_percent(), 120.0)
        and is_equal_approx(game.car.get_rear_grip_percent(), 80.0),
        "Capture grip sliders did not apply 120% front and 80% rear")
    await capture("16-handling-steering-panel.png")
    var resume_button: Button = game.menu.find_child(
        "HandlingSteeringResume", true, false
    ) as Button
    check(resume_button != null, "Handling Lab Resume button is missing")
    if resume_button != null:
        resume_button.pressed.emit()
    await process_frames(5)
    check(game.race_active and game.surface_label.text.contains("40.0°")
        and game.surface_label.text.contains("120%") and game.surface_label.text.contains("80%"),
        "Resumed Handling Lab HUD did not retain steering and grip values")
    await capture("17-handling-steering-hud.png")

    print("STORY_CAPTURE_FAILURES ", failures.size())
    game.queue_free()
    await process_frame
    DirAccess.remove_absolute(output_dir.path_join("controls.cfg"))
    quit(0 if failures.is_empty() else 1)
