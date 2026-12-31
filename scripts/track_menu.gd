class_name TrackMenu
extends CanvasLayer

signal track_selected(track_type: int)
signal car_selected(car_style: int)
signal avatar_selected(avatar_type: int)
signal controls_changed

var best_times: BestTimes
var control_bindings: ControlBindings
var selected_avatar: int = PlayerAvatar.Type.MALE
var selected_car_style: int = CarCatalog.DEFAULT_STYLE
var _first_button: Button
var _avatar_buttons: Array[Button] = []
var _car_buttons: Array[Button] = []
var _time_labels: Dictionary = {}
var _race_center: CenterContainer
var _controls_center: CenterContainer
var _binding_buttons: Dictionary = {}
var _binding_status: Label
var _back_controls_button: Button
var _waiting_action: String = ""
var _waiting_slot: int = -1


func _ready() -> void:
    layer = 10
    if control_bindings == null:
        control_bindings = ControlBindings.new()
        control_bindings.load_from_disk()
    _build_menu()
    visible = false


func open_menu() -> void:
    _show_race_page()
    _update_car_buttons()
    refresh_best_times()
    visible = true
    if _first_button != null:
        _first_button.grab_focus()


func close_menu() -> void:
    _cancel_rebinding()
    visible = false


func _show_controls_page() -> void:
    _cancel_rebinding()
    _race_center.visible = false
    if _controls_center == null:
        _build_controls_page()
    _controls_center.visible = true
    _refresh_binding_buttons()
    _binding_status.text = "Click a key button, then press its replacement."
    if _back_controls_button != null:
        _back_controls_button.grab_focus()


func _show_race_page() -> void:
    _cancel_rebinding()
    if _controls_center != null:
        _controls_center.visible = false
    if _race_center != null:
        _race_center.visible = true
    if visible and _first_button != null:
        _first_button.grab_focus()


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

    if _controls_center != null and _controls_center.visible:
        if event.physical_keycode == KEY_ESCAPE:
            _show_race_page()
            get_viewport().set_input_as_handled()
        return

    if event.physical_keycode == KEY_Z or event.physical_keycode == KEY_C:
        var direction: int = -1 if event.physical_keycode == KEY_Z else 1
        var index: int = CarCatalog.index_for_style(selected_car_style)
        index = (index + direction + CarCatalog.COUNT) % CarCatalog.COUNT
        _select_car(CarCatalog.style_for_index(index))
        get_viewport().set_input_as_handled()
        return

    if event.physical_keycode == KEY_Q or event.physical_keycode == KEY_E:
        var direction: int = -1 if event.physical_keycode == KEY_Q else 1
        _select_avatar((selected_avatar + direction + 2) % 2)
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


func _select_avatar(avatar_type: int) -> void:
    selected_avatar = avatar_type
    _update_avatar_buttons()
    avatar_selected.emit(avatar_type)


func _update_avatar_buttons() -> void:
    for avatar_type in range(_avatar_buttons.size()):
        var button: Button = _avatar_buttons[avatar_type]
        var selected: bool = avatar_type == selected_avatar
        button.text = ""
        var background: Color = Color("356383") if selected else Color("274156")
        var border: Color = Color("ffd95a") if selected else Color("5f7d92")
        var border_width: int = 3 if selected else 2
        button.add_theme_stylebox_override("normal", _avatar_button_style(background, border, border_width))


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
    panel_style.set_content_margin_all(14.0)
    panel.add_theme_stylebox_override("panel", panel_style)
    _race_center.add_child(panel)

    var columns: VBoxContainer = VBoxContainer.new()
    columns.add_theme_constant_override("separation", 6)
    panel.add_child(columns)

    var title_row: HBoxContainer = HBoxContainer.new()
    columns.add_child(title_row)
    var title_spacer: Control = Control.new()
    title_spacer.custom_minimum_size.x = 170.0
    title_row.add_child(title_spacer)
    var title_label: Label = _add_label(title_row, "BASIC RACER", 36, Color.WHITE)
    title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var controls_button: Button = Button.new()
    controls_button.name = "OpenControlsButton"
    controls_button.text = "Controls"
    controls_button.custom_minimum_size = Vector2(170.0, 40.0)
    _style_menu_button(controls_button, 18)
    controls_button.pressed.connect(_show_controls_page)
    title_row.add_child(controls_button)
    _add_label(columns, "Choose your driver", 21, Color("b9cbd8"))

    var avatar_row: HBoxContainer = HBoxContainer.new()
    avatar_row.alignment = BoxContainer.ALIGNMENT_CENTER
    avatar_row.add_theme_constant_override("separation", 16)
    columns.add_child(avatar_row)

    for avatar_type in range(2):
        var avatar_button: Button = Button.new()
        avatar_button.name = "MaleAvatarButton" if avatar_type == PlayerAvatar.Type.MALE else "FemaleAvatarButton"
        avatar_button.custom_minimum_size = Vector2(96.0, 96.0)
        avatar_button.add_theme_stylebox_override("hover", _avatar_button_style(Color("356383"), Color("6fa5c8")))
        avatar_button.add_theme_stylebox_override("pressed", _avatar_button_style(Color("1d3448"), Color("6fa5c8")))
        avatar_button.add_theme_stylebox_override("focus", _avatar_button_style(Color("356383"), Color("a9d7f2"), 3))
        avatar_button.pressed.connect(_select_avatar.bind(avatar_type))
        avatar_row.add_child(avatar_button)
        _avatar_buttons.append(avatar_button)

        var portrait: AvatarPortrait = AvatarPortrait.new()
        portrait.avatar_type = avatar_type
        avatar_button.add_child(portrait)
        portrait.position = Vector2(6.0, 6.0)
        portrait.size = Vector2(84.0, 84.0)

    _update_avatar_buttons()
    _add_label(columns, "Choose a car", 21, Color("b9cbd8"))

    var car_columns: HBoxContainer = HBoxContainer.new()
    car_columns.add_theme_constant_override("separation", 18)
    columns.add_child(car_columns)

    for index in range(CarCatalog.COUNT):
        var car_style: int = CarCatalog.style_for_index(index)
        var definition: Dictionary = CarCatalog.get_definition(car_style)
        var card: VBoxContainer = VBoxContainer.new()
        card.custom_minimum_size = Vector2(280.0, 0.0)
        card.add_theme_constant_override("separation", 6)
        car_columns.add_child(card)

        var button: Button = Button.new()
        button.name = "CarButton_" + str(definition.get("id", index))
        button.text = "%d. %s  |  %s" % [index + 1, str(definition.get("name", "")), str(definition.get("drive", ""))]
        button.tooltip_text = str(definition.get("description", ""))
        button.custom_minimum_size = Vector2(280.0, 44.0)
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
    _add_label(columns, "Choose a track", 21, Color("b9cbd8"))

    var track_columns: HBoxContainer = HBoxContainer.new()
    track_columns.add_theme_constant_override("separation", 18)
    columns.add_child(track_columns)

    for track_type in range(RaceTrack.TRACK_COUNT):
        var card: VBoxContainer = VBoxContainer.new()
        card.custom_minimum_size = Vector2(280.0, 0.0)
        card.add_theme_constant_override("separation", 8)
        track_columns.add_child(card)

        var button: Button = Button.new()
        button.text = "%d. %s" % [track_type + 1, RaceTrack.get_track_name(track_type)]
        button.custom_minimum_size = Vector2(280.0, 46.0)
        button.add_theme_font_size_override("font_size", 22)
        button.add_theme_color_override("font_color", Color.WHITE)
        button.add_theme_color_override("font_hover_color", Color.WHITE)
        button.add_theme_color_override("font_focus_color", Color.WHITE)
        button.add_theme_stylebox_override("normal", _button_style(Color("274156"), Color("274156")))
        button.add_theme_stylebox_override("hover", _button_style(Color("356383"), Color("6fa5c8")))
        button.add_theme_stylebox_override("pressed", _button_style(Color("1d3448"), Color("6fa5c8")))
        button.add_theme_stylebox_override("focus", _button_style(Color("356383"), Color("a9d7f2")))
        button.pressed.connect(_select_track.bind(track_type))
        card.add_child(button)

        _add_label(card, RaceTrack.get_track_description(track_type), 15, Color("b9cbd8"))
        _add_label(card, "Best times", 18, Color.WHITE)

        var labels: Array[Label] = []
        for rank in range(BestTimes.MAX_TIMES):
            var label: Label = _add_label(card, "", 16, Color("d5e2eb"))
            label.custom_minimum_size = Vector2(0.0, 20.0)
            labels.append(label)
        _time_labels[track_type] = labels

    _add_label(columns, "Z / C: car    |    Q / E: driver    |    1-3: quick start    |    Enter: choose", 15, Color("d5e2eb"))
    _add_label(columns, "Esc during a race returns to this menu", 16, Color("d5e2eb"))
    refresh_best_times()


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
    _back_controls_button.pressed.connect(_show_race_page)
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


func _reset_controls() -> void:
    _cancel_rebinding()
    control_bindings.reset_defaults()
    var save_error: Error = control_bindings.save_to_disk()
    controls_changed.emit()
    _refresh_binding_buttons()
    if save_error == OK:
        _binding_status.text = "Default controls restored and saved."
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


func _set_binding_buttons_disabled(disabled: bool) -> void:
    for button in _binding_buttons.values():
        button.disabled = disabled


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


func _avatar_button_style(background: Color, border: Color, border_width: int = 2) -> StyleBoxFlat:
    var style: StyleBoxFlat = StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = border
    style.set_border_width_all(border_width)
    style.set_corner_radius_all(48)
    style.set_content_margin_all(4.0)
    return style


func _button_style(background: Color, border: Color) -> StyleBoxFlat:
    var style: StyleBoxFlat = StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(6)
    style.set_content_margin_all(10.0)
    return style
