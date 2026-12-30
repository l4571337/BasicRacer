class_name TrackMenu
extends CanvasLayer

signal track_selected(track_type: int)

var best_times: BestTimes
var _first_button: Button
var _time_labels: Dictionary = {}


func _ready() -> void:
    layer = 10
    _build_menu()
    visible = false


func open_menu() -> void:
    refresh_best_times()
    visible = true
    if _first_button != null:
        _first_button.grab_focus()


func close_menu() -> void:
    visible = false


func _input(event: InputEvent) -> void:
    if not visible or not event is InputEventKey:
        return
    if not event.pressed or event.echo:
        return

    var selected_type: int = -1
    match event.physical_keycode:
        KEY_1:
            selected_type = RaceTrack.TrackType.OVAL
        KEY_2:
            selected_type = RaceTrack.TrackType.TRI_OVAL
        KEY_3:
            selected_type = RaceTrack.TrackType.S_CIRCUIT

    if selected_type >= 0:
        _select_track(selected_type)
        get_viewport().set_input_as_handled()


func _select_track(track_type: int) -> void:
    track_selected.emit(track_type)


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

    var center: CenterContainer = CenterContainer.new()
    add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var panel: PanelContainer = PanelContainer.new()
    var panel_style: StyleBoxFlat = StyleBoxFlat.new()
    panel_style.bg_color = Color("182634")
    panel_style.border_color = Color("5f7d92")
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(12)
    panel_style.set_content_margin_all(28.0)
    panel.add_theme_stylebox_override("panel", panel_style)
    center.add_child(panel)

    var columns: VBoxContainer = VBoxContainer.new()
    columns.add_theme_constant_override("separation", 12)
    panel.add_child(columns)

    _add_label(columns, "BASIC RACER", 36, Color.WHITE)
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
        button.custom_minimum_size = Vector2(280.0, 50.0)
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

        if track_type == RaceTrack.TrackType.OVAL:
            _first_button = button

        _add_label(card, RaceTrack.get_track_description(track_type), 15, Color("b9cbd8"))
        _add_label(card, "Best times", 18, Color.WHITE)

        var labels: Array[Label] = []
        for rank in range(BestTimes.MAX_TIMES):
            var label: Label = _add_label(card, "", 16, Color("d5e2eb"))
            label.custom_minimum_size = Vector2(0.0, 22.0)
            labels.append(label)
        _time_labels[track_type] = labels

    _add_label(columns, "1-3: quick select    |    Enter: choose", 16, Color("d5e2eb"))
    _add_label(columns, "Esc during a race returns to this menu", 16, Color("d5e2eb"))
    refresh_best_times()


func _add_label(parent: Container, text: String, font_size: int, color: Color) -> Label:
    var label: Label = Label.new()
    label.text = text
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    parent.add_child(label)
    return label


func _button_style(background: Color, border: Color) -> StyleBoxFlat:
    var style: StyleBoxFlat = StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(6)
    style.set_content_margin_all(10.0)
    return style
