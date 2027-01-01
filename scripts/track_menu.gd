class_name TrackMenu
extends CanvasLayer

signal track_selected(track_type: int)
signal car_selected(car_style: int)
signal controls_changed
signal handling_steering_changed(angle_degrees: float)
signal handling_grip_changed(front_percent: float, rear_percent: float)
signal handling_steering_reset
signal resume_requested

enum MenuPage { MODE, RACE, CONTROLS, STORY }

var best_times: BestTimes
var control_bindings: ControlBindings
var selected_car_style: int = CarCatalog.DEFAULT_STYLE
var _first_button: Button
var _driver_preview: DriverPreview
var _car_buttons: Array[Button] = []
var _time_labels: Dictionary = {}
var _mode_page: ModeMenu
var _story_page: StoryMode
var _race_center: CenterContainer
var _controls_center: CenterContainer
var _active_page: int = MenuPage.MODE
var _controls_return_page: int = MenuPage.MODE
var _mode_select_button: Button
var _binding_buttons: Dictionary = {}
var _binding_status: Label
var _back_controls_button: Button
var _alternative_story_checkbox: CheckBox
var _handling_steering_panel: PanelContainer
var _handling_steering_slider: HSlider
var _handling_steering_value_label: Label
var _handling_steering_default_label: Label
var _handling_steering_car_label: Label
var _handling_steering_active: bool = false
var _handling_steering_value: float = 35.0
var _handling_steering_default: float = 35.0
var _handling_front_grip_slider: HSlider
var _handling_rear_grip_slider: HSlider
var _handling_front_grip_value_label: Label
var _handling_rear_grip_value_label: Label
var _handling_front_grip_value: float = 100.0
var _handling_rear_grip_value: float = 100.0
var _waiting_action: String = ""
var _waiting_slot: int = -1


func _ready() -> void:
    layer = 10
    if control_bindings == null:
        control_bindings = ControlBindings.new()
        control_bindings.load_from_disk()
    _build_menu()
    visible = false
    _show_mode_page()
    _driver_preview.set_preview_active(false)
    _story_page.close_story()


func open_mode_menu() -> void:
    visible = true
    _show_mode_page()


func open_menu() -> void:
    _update_car_buttons()
    refresh_best_times()
    visible = true
    _show_race_page()


func set_handling_steering_context(
    active: bool,
    value_degrees: float,
    default_degrees: float,
    front_grip_percent: float = 100.0,
    rear_grip_percent: float = 100.0
) -> void:
    _handling_steering_active = active
    _handling_steering_value = clampf(value_degrees, RacerCar.TEST_STEERING_MIN_DEG, RacerCar.TEST_STEERING_MAX_DEG)
    _handling_steering_default = clampf(default_degrees, RacerCar.TEST_STEERING_MIN_DEG, RacerCar.TEST_STEERING_MAX_DEG)
    _handling_front_grip_value = clampf(front_grip_percent, RacerCar.TEST_GRIP_MIN_PERCENT, RacerCar.TEST_GRIP_MAX_PERCENT)
    _handling_rear_grip_value = clampf(rear_grip_percent, RacerCar.TEST_GRIP_MIN_PERCENT, RacerCar.TEST_GRIP_MAX_PERCENT)
    _sync_handling_steering_panel()


func _sync_handling_steering_panel() -> void:
    if _handling_steering_panel == null:
        return
    _handling_steering_panel.visible = _handling_steering_active
    _driver_preview.visible = not _handling_steering_active
    _handling_steering_slider.set_value_no_signal(_handling_steering_value)
    _handling_steering_value_label.text = "%.1f°" % _handling_steering_value
    _handling_steering_default_label.text = "Car default: %.1f°" % _handling_steering_default
    _handling_front_grip_slider.set_value_no_signal(_handling_front_grip_value)
    _handling_rear_grip_slider.set_value_no_signal(_handling_rear_grip_value)
    _handling_front_grip_value_label.text = "%.0f%%" % _handling_front_grip_value
    _handling_rear_grip_value_label.text = "%.0f%%" % _handling_rear_grip_value
    _handling_steering_car_label.text = CarCatalog.get_car_name(selected_car_style).to_upper()
    _driver_preview.set_preview_active(
        visible and _active_page == MenuPage.RACE and not _handling_steering_active
    )


func _on_handling_steering_slider_changed(value: float) -> void:
    if not _handling_steering_active:
        return
    _handling_steering_value = value
    _handling_steering_value_label.text = "%.1f°" % value
    handling_steering_changed.emit(value)


func _on_handling_front_grip_slider_changed(value: float) -> void:
    if not _handling_steering_active:
        return
    _handling_front_grip_value = value
    _handling_front_grip_value_label.text = "%.0f%%" % value
    _emit_handling_grip_changed()


func _on_handling_rear_grip_slider_changed(value: float) -> void:
    if not _handling_steering_active:
        return
    _handling_rear_grip_value = value
    _handling_rear_grip_value_label.text = "%.0f%%" % value
    _emit_handling_grip_changed()


func _emit_handling_grip_changed() -> void:
    handling_grip_changed.emit(_handling_front_grip_value, _handling_rear_grip_value)


func _on_handling_steering_reset_pressed() -> void:
    if _handling_steering_active:
        handling_steering_reset.emit()


func _on_handling_resume_pressed() -> void:
    if _handling_steering_active:
        resume_requested.emit()


func open_story() -> void:
    _story_page.set_story_variant(StoryMode.StoryVariant.ORIGINAL)
    visible = true
    _show_story_page()


func open_alternative_story() -> void:
    if not control_bindings.is_alternative_story_visible():
        return
    _story_page.set_story_variant(StoryMode.StoryVariant.ALTERNATIVE)
    visible = true
    _show_story_page()


func close_menu() -> void:
    _cancel_rebinding()
    _driver_preview.set_preview_active(false)
    if _story_page != null:
        _story_page.close_story()
    visible = false
    get_viewport().gui_release_focus()


func _hide_pages() -> void:
    if _mode_page != null:
        _mode_page.visible = false
    if _race_center != null:
        _race_center.visible = false
    if _controls_center != null:
        _controls_center.visible = false
    if _story_page != null:
        _story_page.visible = false
        _story_page.close_story()


func _show_mode_page() -> void:
    _cancel_rebinding()
    _hide_pages()
    _active_page = MenuPage.MODE
    _sync_alternative_story_visibility()
    _mode_page.visible = true
    _driver_preview.set_preview_active(false)
    if visible:
        _mode_page.focus_default()


func _show_race_page() -> void:
    _cancel_rebinding()
    _hide_pages()
    _active_page = MenuPage.RACE
    _race_center.visible = true
    _sync_handling_steering_panel()
    if visible and _handling_steering_active and _handling_steering_slider != null:
        _handling_steering_slider.grab_focus()
    elif visible and _first_button != null:
        _first_button.grab_focus()


func _show_story_page() -> void:
    _cancel_rebinding()
    _hide_pages()
    _active_page = MenuPage.STORY
    _story_page.visible = true
    _driver_preview.set_preview_active(false)
    _story_page.open_story()


func _show_controls_page() -> void:
    if _active_page == MenuPage.MODE or _active_page == MenuPage.RACE:
        _controls_return_page = _active_page
    _cancel_rebinding()
    _hide_pages()
    _active_page = MenuPage.CONTROLS
    _driver_preview.set_preview_active(false)
    if _controls_center == null:
        _build_controls_page()
    _controls_center.visible = true
    _refresh_binding_buttons()
    _binding_status.text = "Click a key button, then press its replacement."
    if _back_controls_button != null:
        _back_controls_button.text = "Back to modes" if _controls_return_page == MenuPage.MODE else "Back to tracks"
        _back_controls_button.grab_focus()


func _leave_controls_page() -> void:
    if _controls_return_page == MenuPage.MODE:
        _show_mode_page()
    else:
        _show_race_page()


func _on_story_completed() -> void:
    if _story_page.get_story_variant() == StoryMode.StoryVariant.ALTERNATIVE:
        _mode_page.set_alternative_story_completed(true)
    else:
        _mode_page.set_story_completed(true)


func _input(event: InputEvent) -> void:
    if not visible or not event is InputEventKey:
        return
    if not event.pressed or event.echo:
        return

    if not _waiting_action.is_empty():
        if event.physical_keycode == KEY_ESCAPE:
            _cancel_rebinding()
        else:
            _assign_waiting_key(event.physical_keycode)
        get_viewport().set_input_as_handled()
        return

    if (
        _active_page == MenuPage.RACE
        and _handling_steering_active
        and event.physical_keycode == KEY_ESCAPE
    ):
        resume_requested.emit()
        get_viewport().set_input_as_handled()
        return

    match _active_page:
        MenuPage.CONTROLS:
            if event.physical_keycode == KEY_ESCAPE:
                _leave_controls_page()
                get_viewport().set_input_as_handled()
            return
        MenuPage.STORY:
            if event.physical_keycode == KEY_ESCAPE:
                _show_mode_page()
                get_viewport().set_input_as_handled()
                return
            if event.is_action_pressed(&"advance_dialogue") and not _story_page.should_defer_to_focused_button(event):
                _story_page.advance()
                get_viewport().set_input_as_handled()
            return
        MenuPage.MODE:
            return

    if event.physical_keycode == KEY_Z or event.physical_keycode == KEY_C:
        var direction: int = -1 if event.physical_keycode == KEY_Z else 1
        var index: int = CarCatalog.index_for_style(selected_car_style)
        index = (index + direction + CarCatalog.COUNT) % CarCatalog.COUNT
        _select_car(CarCatalog.style_for_index(index))
        get_viewport().set_input_as_handled()
        return

    var selected_type: int = -1
    match event.physical_keycode:
        KEY_1:
            selected_type = RaceTrack.TrackType.ALPINE
        KEY_2:
            selected_type = RaceTrack.TrackType.CANYON
        KEY_3:
            selected_type = RaceTrack.TrackType.RALLY
        KEY_4:
            selected_type = RaceTrack.TrackType.HANDLING

    if selected_type >= 0:
        _select_track(selected_type)
        get_viewport().set_input_as_handled()


func _select_track(track_type: int) -> void:
    track_selected.emit(track_type)


func _select_car(car_style: int) -> void:
    if not CarCatalog.is_kayque_style(car_style):
        return
    selected_car_style = car_style
    _update_car_buttons()
    _sync_handling_steering_panel()
    car_selected.emit(car_style)


func _update_car_buttons() -> void:
    for index in range(_car_buttons.size()):
        var style: int = CarCatalog.style_for_index(index)
        var button: Button = _car_buttons[index]
        var selected: bool = style == selected_car_style
        var background: Color = Color("356383") if selected else Color("274156")
        var border: Color = Color("ffd95a") if selected else Color("5f7d92")
        var border_width: int = 3 if selected else 2
        button.add_theme_stylebox_override("normal", _car_button_style(background, border, border_width))
        button.add_theme_stylebox_override("hover", _car_button_style(Color("356383"), Color("ffd95a") if selected else Color("6fa5c8"), border_width))
        button.add_theme_stylebox_override("pressed", _car_button_style(Color("1d3448"), border, border_width))
        button.add_theme_stylebox_override("focus", _car_button_style(background, Color("ffd95a") if selected else Color("a9d7f2"), border_width))
    if not _car_buttons.is_empty():
        _first_button = _car_buttons[CarCatalog.index_for_style(selected_car_style)]


func refresh_best_times() -> void:
    if best_times == null:
        return

    for track_type in range(RaceTrack.TRACK_COUNT):
        if not _time_labels.has(track_type):
            continue
        var labels: Array = _time_labels[track_type]
        var times: Array = best_times.get_times(track_type)
        for rank in range(labels.size()):
            var label: Label = labels[rank]
            if rank < times.size():
                label.text = "%d. %s" % [rank + 1, BestTimes.format_time(float(times[rank]))]
            elif rank == 0 and times.is_empty():
                label.text = "No times yet"
            else:
                label.text = ""


func _build_menu() -> void:
    var background: ColorRect = ColorRect.new()
    background.color = Color(0.035, 0.055, 0.08, 0.92)
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    _mode_page = ModeMenu.new()
    _mode_page.name = "ModePage"
    add_child(_mode_page)
    _mode_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _mode_page.story_selected.connect(open_story)
    _mode_page.alternative_story_selected.connect(open_alternative_story)
    _mode_page.racing_selected.connect(open_menu)
    _mode_page.controls_selected.connect(_show_controls_page)
    _mode_page.visible = false

    _race_center = CenterContainer.new()
    add_child(_race_center)
    _race_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var panel: PanelContainer = PanelContainer.new()
    panel.name = "MenuPanel"
    var panel_style: StyleBoxFlat = StyleBoxFlat.new()
    panel_style.bg_color = Color("182634")
    panel_style.border_color = Color("5f7d92")
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(12)
    panel_style.set_content_margin_all(10.0)
    panel.add_theme_stylebox_override("panel", panel_style)
    _race_center.add_child(panel)

    var columns: VBoxContainer = VBoxContainer.new()
    columns.add_theme_constant_override("separation", 1)
    panel.add_child(columns)

    var title_row: HBoxContainer = HBoxContainer.new()
    columns.add_child(title_row)
    var title_spacer: Control = Control.new()
    title_spacer.custom_minimum_size.x = 170.0
    title_row.add_child(title_spacer)
    var title_label: Label = _add_label(title_row, "BASIC RACER", 34, Color.WHITE)
    title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _mode_select_button = Button.new()
    _mode_select_button.name = "ModeSelectButton"
    _mode_select_button.text = "Modes"
    _mode_select_button.custom_minimum_size = Vector2(130.0, 40.0)
    _style_menu_button(_mode_select_button, 18)
    _mode_select_button.pressed.connect(_show_mode_page)
    title_row.add_child(_mode_select_button)
    var controls_button: Button = Button.new()
    controls_button.name = "OpenControlsButton"
    controls_button.text = "Controls"
    controls_button.custom_minimum_size = Vector2(170.0, 40.0)
    _style_menu_button(controls_button, 18)
    controls_button.pressed.connect(_show_controls_page)
    title_row.add_child(controls_button)
    var content: HBoxContainer = HBoxContainer.new()
    content.add_theme_constant_override("separation", 16)
    columns.add_child(content)

    _driver_preview = DriverPreview.new()
    _driver_preview.name = "DriverPreview"
    _driver_preview.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _driver_preview.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    content.add_child(_driver_preview)
    _build_handling_steering_panel(content)

    var choices: VBoxContainer = VBoxContainer.new()
    choices.add_theme_constant_override("separation", 6)
    choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.add_child(choices)

    _add_label(choices, "Choose a car", 20, Color("b9cbd8"))

    var car_grid: GridContainer = GridContainer.new()
    car_grid.columns = 2
    car_grid.add_theme_constant_override("h_separation", 12)
    car_grid.add_theme_constant_override("v_separation", 6)
    choices.add_child(car_grid)

    for index in range(CarCatalog.COUNT):
        var car_style: int = CarCatalog.style_for_index(index)
        var definition: Dictionary = CarCatalog.get_definition(car_style)
        var card: VBoxContainer = VBoxContainer.new()
        card.custom_minimum_size = Vector2(380.0, 0.0)
        card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        card.add_theme_constant_override("separation", 4)
        car_grid.add_child(card)

        var button: Button = Button.new()
        button.name = "CarButton_" + str(definition.get("id", index))
        button.text = "%d. %s  |  %s" % [index + 1, str(definition.get("name", "")), str(definition.get("drive", ""))]
        button.tooltip_text = str(definition.get("description", ""))
        button.custom_minimum_size = Vector2(380.0, 42.0)
        button.add_theme_font_size_override("font_size", 18)
        button.add_theme_color_override("font_color", Color.WHITE)
        button.add_theme_color_override("font_hover_color", Color.WHITE)
        button.add_theme_color_override("font_focus_color", Color.WHITE)
        button.pressed.connect(_select_car.bind(car_style))
        card.add_child(button)
        _car_buttons.append(button)
        if car_style == selected_car_style:
            _first_button = button
        _add_label(card, str(definition.get("behavior", "")), 14, Color("b9cbd8"))

    _update_car_buttons()
    _add_label(choices, "Choose a track", 20, Color("b9cbd8"))

    var track_columns: HBoxContainer = HBoxContainer.new()
    track_columns.add_theme_constant_override("separation", 10)
    choices.add_child(track_columns)

    for track_type in range(RaceTrack.MENU_TRACK_COUNT):
        var card: VBoxContainer = VBoxContainer.new()
        card.custom_minimum_size = Vector2(180.0, 0.0)
        card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        card.add_theme_constant_override("separation", 3)
        track_columns.add_child(card)

        var button: Button = Button.new()
        button.name = "TrackButton_" + str(track_type)
        button.text = "%d. %s" % [track_type + 1, RaceTrack.get_track_name(track_type)]
        button.custom_minimum_size = Vector2(180.0, 42.0)
        button.add_theme_font_size_override("font_size", 17)
        button.add_theme_color_override("font_color", Color.WHITE)
        button.add_theme_color_override("font_hover_color", Color.WHITE)
        button.add_theme_color_override("font_focus_color", Color.WHITE)
        button.add_theme_stylebox_override("normal", _button_style(Color("274156"), Color("274156")))
        button.add_theme_stylebox_override("hover", _button_style(Color("356383"), Color("6fa5c8")))
        button.add_theme_stylebox_override("pressed", _button_style(Color("1d3448"), Color("6fa5c8")))
        button.add_theme_stylebox_override("focus", _button_style(Color("356383"), Color("a9d7f2")))
        button.tooltip_text = RaceTrack.get_track_description(track_type)
        button.pressed.connect(_select_track.bind(track_type))
        card.add_child(button)

        var description_label: Label = _add_label(card, RaceTrack.get_track_description(track_type), 14, Color("b9cbd8"))
        description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        description_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        if track_type == RaceTrack.TrackType.HANDLING:
            _add_label(card, "Free roam | no lap records", 15, Color("fff3b0"))
            var surfaces_label: Label = _add_label(card, "Asphalt | Dirt | Grass\nSand | Ice | Open runoff", 14, Color("d5e2eb"))
            surfaces_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            continue

        _add_label(card, "Best times", 17, Color.WHITE)
        var labels: Array[Label] = []
        for rank in range(BestTimes.MAX_TIMES):
            var label: Label = _add_label(card, "", 14, Color("d5e2eb"))
            label.custom_minimum_size = Vector2(0.0, 16.0)
            labels.append(label)
        _time_labels[track_type] = labels

    _add_label(columns, "Z / C: car    |    1-4: quick start    |    Enter: choose", 15, Color("d5e2eb"))
    _add_label(columns, "Esc during a race returns to this menu", 16, Color("d5e2eb"))
    refresh_best_times()

    _story_page = StoryMode.new()
    _story_page.name = "StoryPage"
    _story_page.control_bindings = control_bindings
    add_child(_story_page)
    _story_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _story_page.race_requested.connect(_select_track)
    _story_page.exit_requested.connect(_show_mode_page)
    _story_page.completed.connect(_on_story_completed)
    _story_page.visible = false
    _story_page.close_story()


func _build_handling_steering_panel(content: HBoxContainer) -> void:
    _handling_steering_panel = PanelContainer.new()
    _handling_steering_panel.name = "HandlingSteeringPanel"
    _handling_steering_panel.custom_minimum_size = Vector2(360.0, 520.0)
    _handling_steering_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    _handling_steering_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    var panel_style: StyleBoxFlat = StyleBoxFlat.new()
    panel_style.bg_color = Color("102b3a")
    panel_style.border_color = Color("f2c14e")
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(12)
    panel_style.set_content_margin_all(14.0)
    _handling_steering_panel.add_theme_stylebox_override("panel", panel_style)
    _handling_steering_panel.visible = false
    content.add_child(_handling_steering_panel)

    var columns: VBoxContainer = VBoxContainer.new()
    columns.alignment = BoxContainer.ALIGNMENT_CENTER
    columns.add_theme_constant_override("separation", 7)
    _handling_steering_panel.add_child(columns)
    _add_label(columns, "LIVE HANDLING TEST", 22, Color.WHITE)
    _handling_steering_car_label = _add_label(columns, "", 16, Color("fff3b0"))
    _handling_steering_car_label.name = "HandlingSteeringCar"
    _handling_steering_value_label = _add_label(columns, "", 36, Color("f2c14e"))
    _handling_steering_value_label.name = "HandlingSteeringValue"

    _handling_steering_slider = HSlider.new()
    _handling_steering_slider.name = "HandlingSteeringSlider"
    _handling_steering_slider.min_value = RacerCar.TEST_STEERING_MIN_DEG
    _handling_steering_slider.max_value = RacerCar.TEST_STEERING_MAX_DEG
    _handling_steering_slider.step = 0.5
    _handling_steering_slider.custom_minimum_size = Vector2(300.0, 36.0)
    _handling_steering_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _handling_steering_slider.tooltip_text = "Use the mouse or arrow keys to adjust in 0.5-degree steps."
    _handling_steering_slider.value_changed.connect(_on_handling_steering_slider_changed)
    columns.add_child(_handling_steering_slider)

    var range_row: HBoxContainer = HBoxContainer.new()
    columns.add_child(range_row)
    var minimum_label: Label = _add_label(range_row, "20°", 14, Color("b9cbd8"))
    minimum_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    minimum_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var maximum_label: Label = _add_label(range_row, "50°", 14, Color("b9cbd8"))
    maximum_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    maximum_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _handling_steering_default_label = _add_label(columns, "", 16, Color("d5e2eb"))
    _handling_steering_default_label.name = "HandlingSteeringDefault"

    var front_grip_row: HBoxContainer = HBoxContainer.new()
    columns.add_child(front_grip_row)
    var front_grip_label: Label = _add_label(front_grip_row, "FRONT GRIP • 50–150%", 12, Color("b9cbd8"))
    front_grip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    front_grip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _handling_front_grip_value_label = _add_label(front_grip_row, "100%", 16, Color("f2c14e"))
    _handling_front_grip_value_label.name = "HandlingFrontGripValue"
    _handling_front_grip_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _handling_front_grip_slider = HSlider.new()
    _handling_front_grip_slider.name = "HandlingFrontGripSlider"
    _handling_front_grip_slider.min_value = RacerCar.TEST_GRIP_MIN_PERCENT
    _handling_front_grip_slider.max_value = RacerCar.TEST_GRIP_MAX_PERCENT
    _handling_front_grip_slider.step = RacerCar.TEST_GRIP_STEP_PERCENT
    _handling_front_grip_slider.custom_minimum_size = Vector2(300.0, 32.0)
    _handling_front_grip_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _handling_front_grip_slider.tooltip_text = "Maximum front tire force. 100% is the catalog default."
    _handling_front_grip_slider.value_changed.connect(_on_handling_front_grip_slider_changed)
    columns.add_child(_handling_front_grip_slider)

    var rear_grip_row: HBoxContainer = HBoxContainer.new()
    columns.add_child(rear_grip_row)
    var rear_grip_label: Label = _add_label(rear_grip_row, "REAR GRIP • 50–150%", 12, Color("b9cbd8"))
    rear_grip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    rear_grip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _handling_rear_grip_value_label = _add_label(rear_grip_row, "100%", 16, Color("f2c14e"))
    _handling_rear_grip_value_label.name = "HandlingRearGripValue"
    _handling_rear_grip_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _handling_rear_grip_slider = HSlider.new()
    _handling_rear_grip_slider.name = "HandlingRearGripSlider"
    _handling_rear_grip_slider.min_value = RacerCar.TEST_GRIP_MIN_PERCENT
    _handling_rear_grip_slider.max_value = RacerCar.TEST_GRIP_MAX_PERCENT
    _handling_rear_grip_slider.step = RacerCar.TEST_GRIP_STEP_PERCENT
    _handling_rear_grip_slider.custom_minimum_size = Vector2(300.0, 32.0)
    _handling_rear_grip_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _handling_rear_grip_slider.tooltip_text = "Maximum rear tire force. 100% is the catalog default."
    _handling_rear_grip_slider.value_changed.connect(_on_handling_rear_grip_slider_changed)
    columns.add_child(_handling_rear_grip_slider)
    var grip_default_label: Label = _add_label(columns, "Force-limit defaults: 100% / 100%", 12, Color("d5e2eb"))
    grip_default_label.name = "HandlingGripDefault"

    var reset_button: Button = Button.new()
    reset_button.name = "HandlingSteeringReset"
    reset_button.text = "Reset all to defaults"
    reset_button.custom_minimum_size = Vector2(280.0, 38.0)
    _style_menu_button(reset_button, 15)
    reset_button.pressed.connect(_on_handling_steering_reset_pressed)
    columns.add_child(reset_button)
    var resume_button: Button = Button.new()
    resume_button.name = "HandlingSteeringResume"
    resume_button.text = "Resume test (Esc)"
    resume_button.custom_minimum_size = Vector2(280.0, 38.0)
    _style_menu_button(resume_button, 15)
    resume_button.pressed.connect(_on_handling_resume_pressed)
    columns.add_child(resume_button)

    var explanation: Label = _add_label(
        columns,
        "Session only • steering + axle force limits\nNormal tracks: catalog steering and 100% grip.",
        12,
        Color("b9cbd8")
    )
    explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    explanation.custom_minimum_size.x = 280.0
    _sync_handling_steering_panel()


func _build_controls_page() -> void:
    _controls_center = CenterContainer.new()
    add_child(_controls_center)
    _controls_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _controls_center.visible = false

    var panel: PanelContainer = PanelContainer.new()
    panel.name = "ControlsPanel"
    var panel_style: StyleBoxFlat = StyleBoxFlat.new()
    panel_style.bg_color = Color("182634")
    panel_style.border_color = Color("5f7d92")
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(12)
    panel_style.set_content_margin_all(24.0)
    panel.add_theme_stylebox_override("panel", panel_style)
    _controls_center.add_child(panel)

    var columns: VBoxContainer = VBoxContainer.new()
    columns.add_theme_constant_override("separation", 10)
    panel.add_child(columns)
    _add_label(columns, "CONTROLS", 32, Color.WHITE)
    _add_label(columns, "Click a key, then press a replacement. Esc cancels.", 16, Color("b9cbd8"))

    var grid: GridContainer = GridContainer.new()
    grid.columns = 4
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 10)
    columns.add_child(grid)

    for action in ControlBindings.EDITABLE_ACTIONS:
        var label: Label = _add_label(grid, control_bindings.get_action_label(action), 17, Color.WHITE)
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
        label.custom_minimum_size = Vector2(220.0, 42.0)
        label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        for slot in range(3):
            if slot < control_bindings.get_slot_count(action):
                var button: Button = Button.new()
                button.name = "Binding_" + action + "_" + str(slot)
                button.custom_minimum_size = Vector2(190.0, 42.0)
                button.set_meta("action", action)
                button.set_meta("slot", slot)
                _style_menu_button(button, 17)
                button.pressed.connect(_begin_rebinding.bind(action, slot))
                grid.add_child(button)
                _binding_buttons[action + ":" + str(slot)] = button
            else:
                var spacer: Control = Control.new()
                spacer.custom_minimum_size = Vector2(190.0, 42.0)
                grid.add_child(spacer)

    var menu_label: Label = _add_label(grid, control_bindings.get_action_label("menu"), 17, Color.WHITE)
    menu_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    menu_label.custom_minimum_size = Vector2(220.0, 42.0)
    menu_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    var fixed_key: Label = _add_label(grid, "Esc (fixed)", 17, Color("b9cbd8"))
    fixed_key.custom_minimum_size = Vector2(190.0, 42.0)
    fixed_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    for i in range(2):
        var spacer: Control = Control.new()
        spacer.custom_minimum_size = Vector2(190.0, 42.0)
        grid.add_child(spacer)

    _alternative_story_checkbox = CheckBox.new()
    _alternative_story_checkbox.name = "AlternativeStoryVisibilityCheckbox"
    _alternative_story_checkbox.text = "Show alternative storyline"
    _alternative_story_checkbox.tooltip_text = "Reveal or hide the separate Canyon Challenge button in the mode menu."
    _alternative_story_checkbox.button_pressed = control_bindings.is_alternative_story_visible()
    _alternative_story_checkbox.toggled.connect(_on_alternative_story_toggled)
    columns.add_child(_alternative_story_checkbox)
    var story_preference_hint: Label = _add_label(
        columns,
        "Reveals a separate Canyon Challenge button in the mode menu. The original story stays available.",
        14,
        Color("b9cbd8")
    )
    story_preference_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

    _binding_status = _add_label(columns, "", 15, Color("d5e2eb"))
    _binding_status.name = "BindingStatus"
    _binding_status.custom_minimum_size = Vector2(780.0, 36.0)

    var button_row: HBoxContainer = HBoxContainer.new()
    button_row.alignment = BoxContainer.ALIGNMENT_CENTER
    button_row.add_theme_constant_override("separation", 16)
    columns.add_child(button_row)
    var reset_button: Button = Button.new()
    reset_button.name = "ResetControlsButton"
    reset_button.text = "Reset defaults"
    reset_button.custom_minimum_size = Vector2(220.0, 44.0)
    _style_menu_button(reset_button, 18)
    reset_button.pressed.connect(_reset_controls)
    button_row.add_child(reset_button)
    _back_controls_button = Button.new()
    _back_controls_button.name = "BackToTracksButton"
    _back_controls_button.text = "Back to tracks"
    _back_controls_button.custom_minimum_size = Vector2(220.0, 44.0)
    _style_menu_button(_back_controls_button, 18)
    _back_controls_button.pressed.connect(_leave_controls_page)
    button_row.add_child(_back_controls_button)

    _add_label(columns, "Changes are saved automatically. Esc always remains menu / back.", 14, Color("b9cbd8"))
    _refresh_binding_buttons()


func _begin_rebinding(action: String, slot: int) -> void:
    _waiting_action = action
    _waiting_slot = slot
    _set_binding_buttons_disabled(true)
    _refresh_binding_buttons()
    _binding_status.text = "Press a new key for %s. Esc cancels." % control_bindings.get_action_label(action)


func _assign_waiting_key(key: int) -> void:
    var action: String = _waiting_action
    var slot: int = _waiting_slot
    if not control_bindings.is_valid_key(key):
        _binding_status.text = "That key is reserved. Choose another key or press Esc."
        return
    var owner: String = control_bindings.get_key_owner(key, action, slot)
    if not owner.is_empty():
        _binding_status.text = "%s is already assigned to %s." % [
            control_bindings.get_key_name(key),
            control_bindings.get_action_label(owner),
        ]
        return
    if not control_bindings.set_key(action, slot, key):
        _binding_status.text = "This key could not be assigned. Choose another key."
        return

    var save_error: Error = control_bindings.save_to_disk()
    controls_changed.emit()
    _waiting_action = ""
    _waiting_slot = -1
    _set_binding_buttons_disabled(false)
    _refresh_binding_buttons()
    if save_error == OK:
        _binding_status.text = "Binding updated and saved."
    else:
        _binding_status.text = "Binding is active, but saving failed."


func _cancel_rebinding() -> void:
    if _waiting_action.is_empty():
        return
    _waiting_action = ""
    _waiting_slot = -1
    _set_binding_buttons_disabled(false)
    _refresh_binding_buttons()
    if _binding_status != null:
        _binding_status.text = "Rebinding cancelled."


func _on_alternative_story_toggled(show_alternative: bool) -> void:
    control_bindings.set_alternative_story_visible(show_alternative)
    _sync_alternative_story_visibility()
    var save_error: Error = control_bindings.save_to_disk()
    controls_changed.emit()
    if _binding_status == null:
        return
    var visibility_text: String = "shown" if show_alternative else "hidden"
    if save_error == OK:
        _binding_status.text = "Alternative storyline %s and saved." % visibility_text
    else:
        _binding_status.text = "Alternative storyline %s, but saving failed." % visibility_text


func _sync_alternative_story_visibility() -> void:
    var show_alternative: bool = (
        control_bindings != null and control_bindings.is_alternative_story_visible()
    )
    if _alternative_story_checkbox != null:
        _alternative_story_checkbox.set_pressed_no_signal(show_alternative)
    if _mode_page != null:
        _mode_page.set_alternative_story_visible(show_alternative)


func _reset_controls() -> void:
    _cancel_rebinding()
    control_bindings.reset_defaults()
    var save_error: Error = control_bindings.save_to_disk()
    controls_changed.emit()
    _refresh_binding_buttons()
    if save_error == OK:
        _binding_status.text = "Default controls restored and saved; alternative storyline hidden."
    else:
        _binding_status.text = "Defaults restored, but saving failed."


func _refresh_binding_buttons() -> void:
    for button in _binding_buttons.values():
        var action: String = str(button.get_meta("action"))
        var slot: int = int(button.get_meta("slot"))
        var waiting: bool = action == _waiting_action and slot == _waiting_slot
        if waiting:
            button.text = "Press key..."
        else:
            button.text = control_bindings.get_key_name(control_bindings.get_key(action, slot))
        var background: Color = Color("6b5b2a") if waiting else Color("274156")
        var border: Color = Color("ffd95a") if waiting else Color("274156")
        button.add_theme_stylebox_override("normal", _button_style(background, border))
    _sync_alternative_story_visibility()
    if _story_page != null:
        _story_page.refresh_controls()


func _set_binding_buttons_disabled(disabled: bool) -> void:
    for button in _binding_buttons.values():
        button.disabled = disabled
    if _alternative_story_checkbox != null:
        _alternative_story_checkbox.disabled = disabled


func _add_label(parent: Container, text: String, font_size: int, color: Color) -> Label:
    var label: Label = Label.new()
    label.text = text
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    parent.add_child(label)
    return label


func _style_menu_button(button: Button, font_size: int) -> void:
    button.add_theme_font_size_override("font_size", font_size)
    button.add_theme_color_override("font_color", Color.WHITE)
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_focus_color", Color.WHITE)
    button.add_theme_stylebox_override("normal", _button_style(Color("274156"), Color("274156")))
    button.add_theme_stylebox_override("hover", _button_style(Color("356383"), Color("6fa5c8")))
    button.add_theme_stylebox_override("pressed", _button_style(Color("1d3448"), Color("6fa5c8")))
    button.add_theme_stylebox_override("focus", _button_style(Color("356383"), Color("a9d7f2")))


func _car_button_style(background: Color, border: Color, border_width: int = 2) -> StyleBoxFlat:
    var style: StyleBoxFlat = _button_style(background, border)
    style.set_border_width_all(border_width)
    return style


func _button_style(background: Color, border: Color) -> StyleBoxFlat:
    var style: StyleBoxFlat = StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(6)
    style.set_content_margin_all(10.0)
    return style
