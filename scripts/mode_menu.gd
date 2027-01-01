class_name ModeMenu
extends Control

signal story_selected
signal alternative_story_selected
signal racing_selected
signal controls_selected

var _panel: PanelContainer
var _story_button: Button
var _alternative_story_button: Button
var _racing_button: Button
var _controls_button: Button
var _story_status: Label


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_page()


func _build_page() -> void:
    var background: ColorRect = ColorRect.new()
    background.color = Color(0.035, 0.055, 0.08, 0.96)
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var center: CenterContainer = CenterContainer.new()
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var panel: PanelContainer = PanelContainer.new()
    panel.name = "ModePanel"
    _panel = panel
    panel.custom_minimum_size = Vector2(920.0, 520.0)
    var panel_style: StyleBoxFlat = _panel_style(Color("182634"), Color("5f7d92"), 14)
    panel_style.set_content_margin_all(30.0)
    panel.add_theme_stylebox_override("panel", panel_style)
    center.add_child(panel)

    var columns: VBoxContainer = VBoxContainer.new()
    columns.add_theme_constant_override("separation", 16)
    panel.add_child(columns)

    var title: Label = _add_label(columns, "BASIC RACER", 44, Color.WHITE)
    title.name = "ModeTitle"
    _add_label(columns, "Choose your mode", 23, Color("b9cbd8"))

    var modes: HBoxContainer = HBoxContainer.new()
    modes.add_theme_constant_override("separation", 20)
    modes.alignment = BoxContainer.ALIGNMENT_CENTER
    columns.add_child(modes)

    _story_button = Button.new()
    _story_button.name = "StoryModeButton"
    _story_button.text = "STORY MODE\nVisual novel • Mina's first run"
    _story_button.custom_minimum_size = Vector2(400.0, 132.0)
    _story_button.add_theme_font_size_override("font_size", 23)
    _style_button(_story_button, Color("38566f"), Color("f2c14e"))
    _story_button.pressed.connect(story_selected.emit)
    modes.add_child(_story_button)

    _alternative_story_button = Button.new()
    _alternative_story_button.name = "AlternativeStoryButton"
    _alternative_story_button.text = "ALTERNATIVE STORY\nVisual novel • The canyon challenge"
    _alternative_story_button.custom_minimum_size = Vector2(400.0, 132.0)
    _alternative_story_button.add_theme_font_size_override("font_size", 23)
    _alternative_story_button.tooltip_text = "Show or hide this story under Controls."
    _style_button(_alternative_story_button, Color("4c466f"), Color("c7b9ff"))
    _alternative_story_button.pressed.connect(alternative_story_selected.emit)
    _alternative_story_button.visible = false
    modes.add_child(_alternative_story_button)

    _racing_button = Button.new()
    _racing_button.name = "RacingModeButton"
    _racing_button.text = "RACING MODE\nChoose a car and track"
    _racing_button.custom_minimum_size = Vector2(400.0, 132.0)
    _racing_button.add_theme_font_size_override("font_size", 23)
    _style_button(_racing_button, Color("274156"), Color("6fa5c8"))
    _racing_button.pressed.connect(racing_selected.emit)
    modes.add_child(_racing_button)

    _story_status = _add_label(
        columns,
        "Meet Mina in a short visual novel and earn her Alpine Ring invitation.",
        17,
        Color("fff3b0")
    )
    _story_status.name = "StoryStatus"
    _story_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    _controls_button = Button.new()
    _controls_button.name = "ModeControlsButton"
    _controls_button.text = "Controls / Advance dialogue key"
    _controls_button.custom_minimum_size = Vector2(360.0, 48.0)
    _controls_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    _style_button(_controls_button, Color("274156"), Color("5f7d92"))
    _controls_button.pressed.connect(controls_selected.emit)
    columns.add_child(_controls_button)

    var details: Label = _add_label(
        columns,
        "Racing Mode keeps every track and the Handling Lab available.\nThe story advance key can be changed under Controls.",
        16,
        Color("d5e2eb")
    )
    details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func set_story_completed(completed: bool) -> void:
    if _story_button == null:
        return
    if completed:
        _story_button.text = "STORY MODE\nAlpine Ring ready • Race or replay"
        _story_status.text = "Sample complete — Mina's Alpine Ring invitation is ready."
    else:
        _story_button.text = "STORY MODE\nVisual novel • Mina's first run"
        _story_status.text = "Meet Mina in a short visual novel and earn her Alpine Ring invitation."


func set_alternative_story_visible(show_alternative: bool) -> void:
    if _alternative_story_button == null:
        return
    _alternative_story_button.visible = show_alternative
    _panel.custom_minimum_size.x = 1180.0 if show_alternative else 920.0
    var button_width: float = 360.0 if show_alternative else 400.0
    var font_size: int = 18 if show_alternative else 23
    for button in [_story_button, _alternative_story_button, _racing_button]:
        button.custom_minimum_size.x = button_width
        button.add_theme_font_size_override("font_size", font_size)


func set_alternative_story_completed(completed: bool) -> void:
    if _alternative_story_button == null:
        return
    if completed:
        _alternative_story_button.text = "ALTERNATIVE STORY\nCanyon challenge ready • Race or replay"
    else:
        _alternative_story_button.text = "ALTERNATIVE STORY\nVisual novel • The canyon challenge"


func focus_default() -> void:
    if _story_button != null:
        _story_button.grab_focus()


func _add_label(parent: Container, text: String, font_size: int, color: Color) -> Label:
    var label: Label = Label.new()
    label.text = text
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    parent.add_child(label)
    return label


func _style_button(button: Button, background: Color, border: Color) -> void:
    button.add_theme_color_override("font_color", Color.WHITE)
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_focus_color", Color.WHITE)
    button.add_theme_stylebox_override("normal", _button_style(background, border))
    button.add_theme_stylebox_override("hover", _button_style(Color("356383"), Color("f2c14e")))
    button.add_theme_stylebox_override("pressed", _button_style(Color("1d3448"), border))
    button.add_theme_stylebox_override("focus", _button_style(background, Color("fff3b0")))


func _panel_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
    var style: StyleBoxFlat = _button_style(background, border)
    style.set_corner_radius_all(radius)
    return style


func _button_style(background: Color, border: Color) -> StyleBoxFlat:
    var style: StyleBoxFlat = StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(8)
    style.set_content_margin_all(12.0)
    return style
