class_name StoryMode
extends Control

signal race_requested(track_type: int)
signal exit_requested
signal completed

const SCENES: Array[Dictionary] = [
    {
        "scene": "garage",
        "title": "The invitation",
        "speaker": "Narrator",
        "text": "Late afternoon at the Alpine Ring. A handwritten invitation waits beside Mina's helmet.",
    },
    {
        "scene": "garage",
        "title": "The invitation",
        "speaker": "Mina",
        "text": "One clean run. That is all the note asked for. I should take it.",
    },
    {
        "scene": "alpine",
        "title": "Mountain road",
        "speaker": "Narrator",
        "text": "Outside, the mountain road shines after the rain. The old Serrano is already waiting.",
    },
    {
        "scene": "alpine",
        "title": "Mountain road",
        "speaker": "Mina",
        "text": "First track: Alpine Ring. No shortcuts—just brake, steer, and trust the car.",
    },
    {
        "scene": "start",
        "title": "The start gate",
        "speaker": "Narrator",
        "text": "The starter raises the flag. Mina's first story race is ready to begin.",
    },
]


class StoryBackdrop:
    extends Control

    var scene_id: String = "garage"

    func _ready() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        resized.connect(queue_redraw)

    func set_scene(value: String) -> void:
        scene_id = value
        queue_redraw()

    func _draw() -> void:
        if size.x <= 1.0 or size.y <= 1.0:
            return
        match scene_id:
            "alpine":
                _draw_alpine(false)
            "start":
                _draw_alpine(true)
            _:
                _draw_garage()

    func _draw_garage() -> void:
        var w: float = size.x
        var h: float = size.y
        draw_rect(Rect2(0.0, 0.0, w, h), Color("17283a"))
        draw_rect(Rect2(0.0, h * 0.68, w, h * 0.32), Color("293e4a"))

        var window: Rect2 = Rect2(w * 0.07, h * 0.11, w * 0.34, h * 0.40)
        draw_rect(window, Color("8bd3ff"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(window.position.x, window.end.y),
            Vector2(window.position.x + window.size.x * 0.42, window.position.y + window.size.y * 0.30),
            Vector2(window.position.x + window.size.x * 0.72, window.end.y),
        ]), Color("657f91"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(window.position.x + window.size.x * 0.36, window.end.y),
            Vector2(window.position.x + window.size.x * 0.74, window.position.y + window.size.y * 0.20),
            Vector2(window.end.x, window.end.y),
        ]), Color("496579"))
        draw_rect(Rect2(window.position + Vector2(window.size.x * 0.48, 0.0), Vector2(8.0, window.size.y)), Color("e8f2ff"))
        draw_rect(Rect2(window.position + Vector2(0.0, window.size.y * 0.48), Vector2(window.size.x, 8.0)), Color("e8f2ff"))

        var bench: Rect2 = Rect2(w * 0.08, h * 0.57, w * 0.34, h * 0.07)
        draw_rect(bench, Color("9a6245"))
        draw_rect(Rect2(bench.position + Vector2(20.0, bench.size.y), Vector2(18.0, h * 0.16)), Color("613e32"))
        draw_rect(Rect2(Vector2(bench.end.x - 38.0, bench.end.y), Vector2(18.0, h * 0.16)), Color("613e32"))
        draw_circle(Vector2(w * 0.18, h * 0.52), 28.0, Color("f2c14e"))
        draw_rect(Rect2(w * 0.18 - 5.0, h * 0.52, 10.0, h * 0.05), Color("d9e1e8"))
        draw_circle(Vector2(w * 0.72, h * 0.16), 44.0, Color("fff3b0"))
        draw_rect(Rect2(w * 0.72 - 5.0, 0.0, 10.0, h * 0.13), Color("435466"))

    func _draw_alpine(start_gate: bool) -> void:
        var w: float = size.x
        var h: float = size.y
        draw_rect(Rect2(0.0, 0.0, w, h), Color("8bd3ff") if not start_gate else Color("9fc8e8"))
        draw_circle(Vector2(w * 0.17, h * 0.17), 58.0, Color("fff3b0"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(0.0, h * 0.64), Vector2(w * 0.20, h * 0.20), Vector2(w * 0.42, h * 0.64),
        ]), Color("657f91"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(w * 0.20, h * 0.64), Vector2(w * 0.52, h * 0.13), Vector2(w * 0.82, h * 0.64),
        ]), Color("496579"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(w * 0.60, h * 0.64), Vector2(w * 0.84, h * 0.27), Vector2(w, h * 0.64),
        ]), Color("718a99"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(w * 0.12, h * 0.34), Vector2(w * 0.20, h * 0.20), Vector2(w * 0.28, h * 0.34),
        ]), Color("eef6fb"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(w * 0.43, h * 0.28), Vector2(w * 0.52, h * 0.13), Vector2(w * 0.62, h * 0.30),
        ]), Color("eef6fb"))
        draw_rect(Rect2(0.0, h * 0.62, w, h * 0.38), Color("4d7b52"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(w * 0.44, h * 0.60), Vector2(w * 0.58, h * 0.60),
            Vector2(w * 0.82, h), Vector2(w * 0.12, h),
        ]), Color("263238"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(w * 0.49, h * 0.60), Vector2(w * 0.51, h * 0.60),
            Vector2(w * 0.55, h), Vector2(w * 0.43, h),
        ]), Color("f4e7b0"))

        for tree_x in [0.06, 0.15, 0.76, 0.88, 0.95]:
            var x: float = w * float(tree_x)
            var y: float = h * 0.62
            draw_rect(Rect2(x - 5.0, y - 35.0, 10.0, 48.0), Color("69483a"))
            draw_colored_polygon(PackedVector2Array([
                Vector2(x, y - 125.0), Vector2(x - 38.0, y - 30.0), Vector2(x + 38.0, y - 30.0),
            ]), Color("2f5d46"))

        if start_gate:
            var line_y: float = h * 0.74
            for index in range(16):
                var color: Color = Color("f4f4f4") if index % 2 == 0 else Color("17202a")
                draw_rect(Rect2(w * 0.28 + index * w * 0.028, line_y, w * 0.028, 24.0), color)
            draw_rect(Rect2(w * 0.25, h * 0.30, 18.0, h * 0.47), Color("e8e1d5"))
            draw_rect(Rect2(w * 0.75, h * 0.30, 18.0, h * 0.47), Color("e8e1d5"))
            draw_rect(Rect2(w * 0.25, h * 0.30, w * 0.50, 54.0), Color("f2c14e"))
            for index in range(10):
                draw_rect(Rect2(w * 0.25 + index * w * 0.05, h * 0.30, w * 0.025, 54.0), Color("17202a"))


var control_bindings: ControlBindings
var _backdrop: StoryBackdrop
var _preview: DriverPreview
var _scene_label: Label
var _speaker_label: Label
var _text_label: Label
var _key_hint: Label
var _continue_button: Button
var _replay_button: Button
var _back_button: Button
var _index: int = 0
var _active: bool = false
var _completed: bool = false
var _reward_visible: bool = false


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    if control_bindings == null:
        control_bindings = ControlBindings.new()
    _build_page()


func _build_page() -> void:
    _backdrop = StoryBackdrop.new()
    _backdrop.name = "StoryBackdrop"
    add_child(_backdrop)
    _backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var top_bar: HBoxContainer = HBoxContainer.new()
    top_bar.add_theme_constant_override("separation", 16)
    add_child(top_bar)
    top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    top_bar.offset_left = 36.0
    top_bar.offset_top = 22.0
    top_bar.offset_right = -36.0
    top_bar.offset_bottom = 70.0

    var title: Label = Label.new()
    title.text = "STORY MODE  •  MINA'S FIRST RUN"
    title.add_theme_font_size_override("font_size", 26)
    title.add_theme_color_override("font_color", Color.WHITE)
    title.add_theme_color_override("font_outline_color", Color("17202a"))
    title.add_theme_constant_override("outline_size", 5)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    top_bar.add_child(title)

    _back_button = Button.new()
    _back_button.name = "StoryBackButton"
    _back_button.text = "Back to modes"
    _back_button.custom_minimum_size = Vector2(200.0, 44.0)
    _style_button(_back_button)
    _back_button.pressed.connect(exit_requested.emit)
    top_bar.add_child(_back_button)

    var character_tag: Label = Label.new()
    character_tag.text = "MINA  •  WAITRESS"
    character_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    character_tag.add_theme_font_size_override("font_size", 18)
    character_tag.add_theme_color_override("font_color", Color("fff3b0"))
    character_tag.add_theme_color_override("font_outline_color", Color("17202a"))
    character_tag.add_theme_constant_override("outline_size", 4)
    add_child(character_tag)
    character_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    character_tag.offset_left = -470.0
    character_tag.offset_top = 76.0
    character_tag.offset_right = -50.0
    character_tag.offset_bottom = 104.0

    _preview = DriverPreview.new()
    _preview.name = "StoryCharacter"
    add_child(_preview)
    _preview.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    _preview.offset_left = -470.0
    _preview.offset_top = 108.0
    _preview.offset_right = -50.0
    _preview.offset_bottom = 638.0
    _preview.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
    for node in _preview.get_preview_viewport().get_children():
        if node is MeshInstance3D:
            node.visible = false

    var dialogue: PanelContainer = PanelContainer.new()
    dialogue.name = "DialoguePanel"
    var dialogue_style: StyleBoxFlat = StyleBoxFlat.new()
    dialogue_style.bg_color = Color(0.055, 0.09, 0.13, 0.95)
    dialogue_style.border_color = Color("f2c14e")
    dialogue_style.set_border_width_all(2)
    dialogue_style.set_corner_radius_all(12)
    dialogue_style.set_content_margin_all(18.0)
    dialogue.add_theme_stylebox_override("panel", dialogue_style)
    add_child(dialogue)
    dialogue.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    dialogue.offset_left = 36.0
    dialogue.offset_top = -250.0
    dialogue.offset_right = -36.0
    dialogue.offset_bottom = -24.0

    var columns: VBoxContainer = VBoxContainer.new()
    columns.add_theme_constant_override("separation", 5)
    dialogue.add_child(columns)

    _scene_label = _add_label(columns, "", 14, Color("b9cbd8"))
    _scene_label.name = "StorySceneLabel"
    _scene_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _speaker_label = _add_label(columns, "", 24, Color("f2c14e"))
    _speaker_label.name = "StorySpeakerLabel"
    _speaker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _text_label = _add_label(columns, "", 20, Color.WHITE)
    _text_label.name = "StoryTextLabel"
    _text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _text_label.custom_minimum_size.y = 70.0
    _text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL

    var button_row: HBoxContainer = HBoxContainer.new()
    button_row.add_theme_constant_override("separation", 12)
    columns.add_child(button_row)
    _key_hint = _add_label(button_row, "", 15, Color("d5e2eb"))
    _key_hint.name = "StoryKeyHint"
    _key_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _key_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _key_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

    _replay_button = Button.new()
    _replay_button.name = "StoryReplayButton"
    _replay_button.text = "Replay story"
    _replay_button.custom_minimum_size = Vector2(180.0, 44.0)
    _style_button(_replay_button)
    _replay_button.pressed.connect(replay)
    _replay_button.visible = false
    button_row.add_child(_replay_button)

    _continue_button = Button.new()
    _continue_button.name = "StoryContinueButton"
    _continue_button.text = "Continue"
    _continue_button.custom_minimum_size = Vector2(240.0, 44.0)
    _style_button(_continue_button)
    _continue_button.pressed.connect(advance)
    button_row.add_child(_continue_button)


func open_story() -> void:
    _active = true
    if _completed:
        _show_reward(false)
    else:
        _index = 0
        _show_line()


func close_story() -> void:
    _active = false
    if _preview != null:
        _preview.set_preview_active(false)
    if InputMap.has_action(&"advance_dialogue"):
        Input.action_release(&"advance_dialogue")


func advance() -> void:
    if not _active or not is_visible_in_tree():
        return
    if _reward_visible:
        race_requested.emit(RaceTrack.TrackType.ALPINE)
        return
    if _index < SCENES.size() - 1:
        _index += 1
        _show_line()
    else:
        _show_reward(true)


func replay() -> void:
    if not _active:
        return
    _index = 0
    _show_line()


func refresh_controls() -> void:
    if _key_hint == null:
        return
    var key_name: String = "Enter"
    if control_bindings != null and control_bindings.get_slot_count("advance_dialogue") > 0:
        key_name = control_bindings.get_key_name(control_bindings.get_key("advance_dialogue", 0))
    _key_hint.text = "Advance: %s   •   Esc: Modes" % key_name


func is_reward_visible() -> bool:
    return _reward_visible


func is_completed() -> bool:
    return _completed


func get_current_index() -> int:
    return _index


func get_character_preview() -> DriverPreview:
    return _preview


func should_defer_to_focused_button(event: InputEvent) -> bool:
    # Back and Replay keep standard keyboard activation. Continue is handled
    # by the story action before GUI input, preventing a second advancement.
    if not event.is_action_pressed(&"ui_accept"):
        return false
    var focus: Control = get_viewport().gui_get_focus_owner()
    return focus == _back_button or (_replay_button.visible and focus == _replay_button)


func _show_line() -> void:
    _reward_visible = false
    var entry: Dictionary = SCENES[_index]
    _backdrop.set_scene(str(entry.scene))
    _scene_label.text = "%d / %d   •   %s" % [_index + 1, SCENES.size(), str(entry.title).to_upper()]
    _speaker_label.text = str(entry.speaker)
    _speaker_label.add_theme_color_override("font_color", Color("f2c14e") if str(entry.speaker) == "Mina" else Color("b9d7ea"))
    _text_label.text = str(entry.text)
    _continue_button.text = "Continue"
    _replay_button.visible = false
    _preview.set_preview_active(_active)
    refresh_controls()
    if _active and is_visible_in_tree():
        _continue_button.grab_focus()


func _show_reward(announce: bool) -> void:
    var first_completion: bool = not _completed
    _completed = true
    _reward_visible = true
    _backdrop.set_scene("start")
    _scene_label.text = "SAMPLE COMPLETE   •   STORY REWARD"
    _speaker_label.text = "ALPINE RING READY"
    _speaker_label.add_theme_color_override("font_color", Color("f2c14e"))
    _text_label.text = "Mina earned her Alpine Ring invitation. Start the race when you are ready, or replay this sample."
    _continue_button.text = "Race Alpine Ring"
    _replay_button.visible = true
    _preview.set_preview_active(_active)
    refresh_controls()
    if _active and is_visible_in_tree():
        _continue_button.grab_focus()
    if announce and first_completion:
        completed.emit()


func _add_label(parent: Container, text: String, font_size: int, color: Color) -> Label:
    var label: Label = Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    parent.add_child(label)
    return label


func _style_button(button: Button) -> void:
    button.add_theme_font_size_override("font_size", 17)
    button.add_theme_color_override("font_color", Color.WHITE)
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_focus_color", Color.WHITE)
    button.add_theme_stylebox_override("normal", _button_style(Color("274156"), Color("5f7d92")))
    button.add_theme_stylebox_override("hover", _button_style(Color("356383"), Color("f2c14e")))
    button.add_theme_stylebox_override("pressed", _button_style(Color("1d3448"), Color("f2c14e")))
    button.add_theme_stylebox_override("focus", _button_style(Color("356383"), Color("fff3b0")))


func _button_style(background: Color, border: Color) -> StyleBoxFlat:
    var style: StyleBoxFlat = StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(7)
    style.set_content_margin_all(9.0)
    return style
