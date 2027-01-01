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


func verify_story_container() -> void:
    var file: FileAccess = FileAccess.open("res://assets/models/driver_female_story.glb", FileAccess.READ)
    check(file != null, "Could not open the checked-in story GLB")
    if file == null:
        return
    var magic: String = file.get_buffer(4).get_string_from_ascii()
    var version: int = file.get_32()
    var total_length: int = file.get_32()
    var json_length: int = file.get_32()
    var json_type: int = file.get_32()
    check(magic == "glTF" and version == 2 and total_length == file.get_length(),
        "Story GLB header/length is invalid")
    check(json_type == 0x4E4F534A, "Story GLB JSON chunk is missing")
    var document: Variant = JSON.parse_string(file.get_buffer(json_length).get_string_from_utf8())
    check(document is Dictionary, "Story GLB JSON is invalid")
    if not document is Dictionary:
        file.close()
        return
    var bin_length: int = file.get_32()
    var bin_type: int = file.get_32()
    check(bin_type == 0x004E4942 and bin_length == file.get_length() - file.get_position(),
        "Story GLB BIN chunk is invalid")
    var images: Array = document.get("images", [])
    var views: Array = document.get("bufferViews", [])
    check(images.size() == 18, "Story GLB does not contain all 18 embedded images")
    for image in images:
        check(image.has("bufferView") and not image.has("uri"), "Story image is not embedded")
        if image.has("bufferView"):
            var view_index: int = int(image["bufferView"])
            check(view_index >= 0 and view_index < views.size(), "Story image bufferView is invalid")
            if view_index >= 0 and view_index < views.size():
                var view: Dictionary = views[view_index]
                check(int(view.get("byteOffset", 0)) + int(view.get("byteLength", 0)) <= bin_length,
                    "Story image exceeds the BIN chunk")
    check(document.get("materials", []).size() == 17, "Story material count changed")
    check(document.get("skins", []).size() == 1, "Story GLB must have exactly one skin")
    var animations: Array = document.get("animations", [])
    check(animations.size() == 1, "Story GLB must have exactly one animation")
    if animations.size() == 1:
        check(str(animations[0].get("name", "")).contains("Invitation_Idle"),
            "Story GLB animation name is wrong")
    for mesh in document.get("meshes", []):
        var mesh_name: String = str(mesh.get("name", ""))
        var expect_second_set: bool = mesh_name.begins_with("Body")
        for primitive in mesh.get("primitives", []):
            var attributes: Dictionary = primitive.get("attributes", {})
            check(attributes.has("JOINTS_0") and attributes.has("WEIGHTS_0"),
                "Story primitive is missing its base skin: " + mesh_name)
            check(attributes.has("JOINTS_1") == expect_second_set
                and attributes.has("WEIGHTS_1") == expect_second_set,
                "Story primitive has the wrong second skin set: " + mesh_name)
    file.close()
    print("STORY_CONTAINER_OK images=", images.size(), " animations=", animations.size())


func verify_skin_weights(preview: DriverPreview, node_name: String, expected_stride: int) -> void:
    var mesh_instance: MeshInstance3D = preview.find_child(node_name, true, false) as MeshInstance3D
    check(mesh_instance != null and mesh_instance.skin != null and mesh_instance.mesh != null,
        "Story skin/mesh is missing: " + node_name)
    if mesh_instance == null or mesh_instance.skin == null or mesh_instance.mesh == null:
        return
    var skin: Skin = mesh_instance.skin
    check(mesh_instance.mesh.get_surface_count() > 0, "Story mesh has no surfaces: " + node_name)
    for surface_index in range(mesh_instance.mesh.get_surface_count()):
        var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
        var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
        var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
        var vertex_count: int = vertices.size()
        check(vertex_count > 0, "Story surface is empty: " + node_name)
        if vertex_count == 0:
            continue
        check(bones.size() == weights.size() and bones.size() == vertex_count * expected_stride,
            "Story weight stride is wrong for %s surface %d" % [node_name, surface_index])
        if bones.size() != weights.size() or bones.size() != vertex_count * expected_stride:
            continue
        var bad_sums: int = 0
        var unweighted: int = 0
        var invalid_binds: int = 0
        for index in range(vertex_count):
            var total: float = 0.0
            var has_weight: bool = false
            for joint in range(expected_stride):
                var offset: int = index * expected_stride + joint
                var weight: float = weights[offset]
                total += weight
                if weight > 0.0:
                    has_weight = true
                    var bind: int = bones[offset]
                    if bind < 0 or bind >= skin.get_bind_count():
                        invalid_binds += 1
            if not has_weight:
                unweighted += 1
            if absf(total - 1.0) > 0.001:
                bad_sums += 1
        check(unweighted == 0, "Story surface has unweighted vertices: " + node_name)
        check(bad_sums == 0, "Story surface has unnormalized weights: " + node_name)
        check(invalid_binds == 0, "Story surface has invalid bind indices: " + node_name)
    print("STORY_SKIN_OK ", node_name, " surfaces=", mesh_instance.mesh.get_surface_count(),
        " stride=", expected_stride)


func verify_motion_bounds(preview: DriverPreview, player: AnimationPlayer, skeleton: Skeleton3D) -> void:
    var model: Node3D = preview.find_child("WaitressStory", true, false) as Node3D
    var viewport: SubViewport = preview.get_preview_viewport()
    var camera: Camera3D = viewport.get_camera_3d()
    check(model != null and camera != null, "Story motion camera/model is missing")
    if model == null or camera == null:
        return
    var envelope: AABB = preview.get_motion_bounds()
    var viewport_size: Vector2 = Vector2(viewport.size)
    check(viewport_size.x > 1.0 and viewport_size.y > 1.0, "Story preview viewport has no usable size")
    player.pause()
    for time in [0.0, 0.75, 1.5, 2.25, 3.0, 3.75, 4.5, 5.25, 6.0]:
        player.seek(time, true)
        await process_frame
        var local: AABB = preview._posed_model_bounds(model, skeleton)
        var contained: bool = (
            local.position.x >= envelope.position.x - 0.0001
            and local.position.y >= envelope.position.y - 0.0001
            and local.position.z >= envelope.position.z - 0.0001
            and local.end.x <= envelope.end.x + 0.0001
            and local.end.y <= envelope.end.y + 0.0001
            and local.end.z <= envelope.end.z + 0.0001
        )
        check(contained, "Motion envelope does not contain posed bounds at %.2f s" % time)
        var minimum: Vector2 = Vector2(1000000.0, 1000000.0)
        var maximum: Vector2 = Vector2(-1000000.0, -1000000.0)
        var behind: bool = false
        for x in [local.position.x, local.end.x]:
            for y in [local.position.y, local.end.y]:
                for z in [local.position.z, local.end.z]:
                    var world: Vector3 = model.global_transform * Vector3(x, y, z)
                    behind = behind or camera.is_position_behind(world)
                    var projected: Vector2 = camera.unproject_position(world)
                    minimum = Vector2(minf(minimum.x, projected.x), minf(minimum.y, projected.y))
                    maximum = Vector2(maxf(maximum.x, projected.x), maxf(maximum.y, projected.y))
        check(not behind, "Story motion crosses behind the camera at %.2f s" % time)
        check(minimum.x >= -1.0 and minimum.y >= -1.0
            and maximum.x <= viewport_size.x + 1.0 and maximum.y <= viewport_size.y + 1.0,
            "Story camera crops posed bounds at %.2f s: %s..%s viewport=%s" % [
                time, str(minimum), str(maximum), str(viewport_size)
            ])
        print("STORY_MOTION_BOUNDS ", time, " local=", local, " screen=", minimum, "..", maximum)


func _on_story_completed() -> void:
    completion_counter[0] += 1


func _run() -> void:
    verify_story_container()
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
    var racing_preview: DriverPreview = game.menu._driver_preview
    check(racing_preview.model_scene == DriverPreview.WAITRESS_MODEL, "Racing menu replaced the approved static model")
    check(not racing_preview.story_animation_enabled and racing_preview.get_animation_player() == null,
        "Story animation leaked into the racing menu")
    check(racing_preview.get_pedestal() != null and racing_preview.get_pedestal().visible,
        "Racing menu pedestal is missing")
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
    check(StoryMode.GARAGE_BACKGROUND.get_width() == 1280 and StoryMode.GARAGE_BACKGROUND.get_height() == 720,
        "Garage Krita export is not 1280x720")
    var expected_scenes: Array[String] = ["garage", "garage", "alpine", "alpine", "start"]
    check(StoryMode.SCENES.size() == expected_scenes.size(), "Story scene count changed unexpectedly")
    for index in range(expected_scenes.size()):
        if index < StoryMode.SCENES.size():
            check(str(StoryMode.SCENES[index].scene) == expected_scenes[index],
                "Unexpected story scene at index %d" % index)

    var preview: DriverPreview = story.get_character_preview()
    check(story.get_alternative_portrait() != null and not story.get_alternative_portrait().is_visible_in_tree(),
        "Alternative image portrait leaked into the original story")
    var player: AnimationPlayer
    var skeleton: Skeleton3D
    check(preview != null and preview.is_visible_in_tree(), "Story character preview is missing")
    if preview != null:
        check(preview.get_preview_viewport().own_world_3d, "Story character does not use an independent 3D viewport")
        check(preview.find_child("WaitressModel", true, false) != null, "Story character model is missing")
        check(preview.get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_ALWAYS, "Story character preview is not active")
        check(preview.model_scene == DriverPreview.STORY_WAITRESS_MODEL and preview.story_animation_enabled,
            "Story preview did not select the separate animated model")
        check(preview.get_story_scene() == "garage", "Story preview did not select garage motion")
        check(preview.get_pedestal() != null and not preview.get_pedestal().visible,
            "Story preview should hide the racing pedestal")
        verify_skin_weights(preview, "Body", 8)
        verify_skin_weights(preview, "Face", 4)
        verify_skin_weights(preview, "Hair001", 4)
        check_rect(preview.get_global_rect(), "STORY_CHARACTER_RECT ")
        player = preview.get_animation_player()
        skeleton = preview.get_skeleton()
        check(player != null and skeleton != null, "Story animation player or skeleton is missing")
        if player != null and skeleton != null:
            check(str(player.current_animation).contains("Invitation_Idle"), "Invitation_Idle is not the active story clip")
            if str(player.current_animation).contains("Invitation_Idle"):
                var clip: Animation = player.get_animation(player.current_animation)
                check(absf(clip.length - 6.0) < 0.001, "Story clip is not exactly six seconds")
                check(clip.loop_mode == Animation.LOOP_LINEAR, "Story clip does not loop")
                check(clip.get_track_count() == 333, "Story clip did not preserve all 111 bone TRS tracks")
            var hand: int = skeleton.find_bone("J_Bip_R_Hand")
            var leg: int = skeleton.find_bone("J_Bip_L_LowerLeg")
            check(hand >= 0 and leg >= 0, "Story skeleton is missing required bones")
            if hand >= 0:
                player.pause()
                player.seek(0.0, true)
                var start_pose: Transform3D = skeleton.get_bone_global_pose(hand)
                player.seek(3.0, true)
                var reach_pose: Transform3D = skeleton.get_bone_global_pose(hand)
                var reach_distance: float = start_pose.origin.distance_to(reach_pose.origin)
                check(reach_distance > 0.15 and reach_distance < 0.30,
                    "Story reach is missing or too large: %f" % reach_distance)
                player.seek(6.0, true)
                var end_pose: Transform3D = skeleton.get_bone_global_pose(hand)
                check(start_pose.is_equal_approx(end_pose), "Story clip loop endpoints differ")
                if leg >= 0:
                    player.seek(0.0, true)
                    var leg_start: Transform3D = skeleton.get_bone_global_pose(leg)
                    player.seek(3.0, true)
                    var leg_reach: Transform3D = skeleton.get_bone_global_pose(leg)
                    check(leg_start.is_equal_approx(leg_reach), "Constant standing-pose leg track was lost")
                await verify_motion_bounds(preview, player, skeleton)
                preview.restart_story_animation()
                await process_frames(2)
                check(player.is_playing(), "Story clip did not resume in the garage")
    var dialogue: Control = story.find_child("DialoguePanel", true, false) as Control
    if dialogue != null:
        check_rect(dialogue.get_global_rect(), "DIALOGUE_PANEL_RECT ")

    if player != null:
        player.seek(1.25, true)
    var position_before_advance: float = player.current_animation_position if player != null else 0.0
    await send_key(KEY_ENTER)
    check(story.get_current_index() == 1, "Default Enter did not advance Continue exactly once")
    if player != null:
        check(player.is_playing() and player.current_animation_position >= position_before_advance,
            "Advancing between garage lines restarted the clip")
    story.replay()
    await process_frame
    check(story.get_current_index() == 0, "Could not reset the story after the real Enter-key check")
    if player != null:
        check(player.current_animation_position < 0.25, "Replay did not restart the invitation clip")
        player.seek(1.5, true)
        preview.set_preview_active(false)
        var hidden_position: float = player.current_animation_position
        await process_frames(3)
        check(not player.is_playing() and absf(player.current_animation_position - hidden_position) < 0.0001,
            "Hidden story preview kept advancing its animation")
        preview.set_preview_active(true)
        await process_frames(2)
        check(player.is_playing() and player.current_animation_position >= hidden_position,
            "Visible story preview did not resume its paused clip")

    var actual_scenes: Array[String] = []
    for step in range(StoryMode.SCENES.size()):
        actual_scenes.append(story._backdrop.scene_id)
        if story._backdrop.scene_id != "garage" and player != null:
            check(player.current_animation_position == 0.0 and not player.is_playing(),
                "Non-garage scene did not hold the approved standing pose")
        var angle_before: float = preview.get_turntable().rotation.y
        story.advance()
        await process_frame
        var angle_after: float = preview.get_turntable().rotation.y
        check(absf(angle_after - angle_before) <= 0.15,
            "Turntable angle snapped during a story scene transition")
    check(actual_scenes == expected_scenes, "Story did not present the exact garage/alpine/start sequence")
    if player != null:
        check(player.current_animation_position == 0.0 and not player.is_playing(),
            "Story reward did not hold the approved standing pose")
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
