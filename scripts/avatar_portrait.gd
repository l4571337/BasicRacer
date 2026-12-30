class_name AvatarPortrait
extends Control

var avatar_type: int = PlayerAvatar.Type.MALE


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    resized.connect(queue_redraw)


func set_avatar_type(type: int) -> void:
    avatar_type = type
    queue_redraw()


func _draw() -> void:
    var side: float = minf(size.x, size.y)
    if side <= 0.0:
        return
    var portrait_scale: float = side / 100.0
    draw_set_transform((size - Vector2(side, side)) * 0.5, 0.0, Vector2.ONE * portrait_scale)

    var female: bool = avatar_type == PlayerAvatar.Type.FEMALE
    var skin: Color = PlayerAvatar.get_skin_color(avatar_type)
    var hair: Color = PlayerAvatar.get_hair_color(avatar_type)
    var suit: Color = PlayerAvatar.get_suit_color(avatar_type)
    var accent: Color = PlayerAvatar.get_accent_color(avatar_type)
    var eye: Color = PlayerAvatar.get_eye_color(avatar_type)
    var background: Color = Color("edd8ff") if female else Color("d8efff")
    var ink: Color = Color("27233a")

    draw_circle(Vector2(50.0, 50.0), 48.0, background)
    draw_circle(Vector2(50.0, 50.0), 45.0, background.lightened(0.18))

    if female:
        _ellipse(Vector2(50.0, 43.0), Vector2(28.0, 33.0), hair)
        _polygon([Vector2(26.0, 38.0), Vector2(17.0, 88.0), Vector2(34.0, 82.0), Vector2(36.0, 45.0)], hair)
        _polygon([Vector2(74.0, 38.0), Vector2(83.0, 88.0), Vector2(66.0, 82.0), Vector2(64.0, 45.0)], hair)
        _ellipse(Vector2(76.0, 60.0), Vector2(10.0, 24.0), hair.darkened(0.08))

    # Fitted, high-neck racing outfits with no explicit details.
    _polygon([
        Vector2(12.0, 100.0), Vector2(18.0, 85.0), Vector2(35.0, 76.0),
        Vector2(65.0, 76.0), Vector2(82.0, 85.0), Vector2(88.0, 100.0)
    ], suit)
    _polygon([
        Vector2(34.0, 78.0), Vector2(66.0, 78.0),
        Vector2(62.0, 100.0), Vector2(38.0, 100.0)
    ], suit.darkened(0.08))

    if female:
        _polygon([Vector2(18.0, 85.0), Vector2(27.0, 79.0), Vector2(21.0, 100.0), Vector2(11.0, 100.0)], skin)
        _polygon([Vector2(82.0, 85.0), Vector2(73.0, 79.0), Vector2(79.0, 100.0), Vector2(89.0, 100.0)], skin)
        _polygon([Vector2(18.0, 84.0), Vector2(29.0, 77.0), Vector2(35.0, 83.0), Vector2(23.0, 91.0)], suit)
        _polygon([Vector2(82.0, 84.0), Vector2(71.0, 77.0), Vector2(65.0, 83.0), Vector2(77.0, 91.0)], suit)
    else:
        _polygon([Vector2(18.0, 85.0), Vector2(29.0, 78.0), Vector2(34.0, 88.0), Vector2(25.0, 94.0)], suit.lightened(0.06))
        _polygon([Vector2(82.0, 85.0), Vector2(71.0, 78.0), Vector2(66.0, 88.0), Vector2(75.0, 94.0)], suit.lightened(0.06))
        _polygon([Vector2(25.0, 93.0), Vector2(34.0, 88.0), Vector2(29.0, 100.0), Vector2(20.0, 100.0)], skin)
        _polygon([Vector2(75.0, 93.0), Vector2(66.0, 88.0), Vector2(71.0, 100.0), Vector2(80.0, 100.0)], skin)

    draw_rect(Rect2(43.0, 63.0, 14.0, 17.0), skin)
    _polygon([Vector2(42.0, 75.0), Vector2(58.0, 75.0), Vector2(55.0, 81.0), Vector2(45.0, 81.0)], accent)
    _line(Vector2(35.0, 84.0), Vector2(31.0, 100.0), accent, 2.0)
    _line(Vector2(65.0, 84.0), Vector2(69.0, 100.0), accent, 2.0)
    draw_rect(Rect2(47.0, 84.0, 6.0, 16.0), accent)

    draw_circle(Vector2(27.0, 45.0), 4.0, skin)
    draw_circle(Vector2(73.0, 45.0), 4.0, skin)
    _ellipse(Vector2(50.0, 43.0), Vector2(23.0, 27.0), skin)

    _ellipse(Vector2(50.0, 29.0), Vector2(24.0, 16.0), hair)
    if female:
        _polygon([
            Vector2(27.0, 34.0), Vector2(31.0, 20.0), Vector2(43.0, 25.0),
            Vector2(55.0, 17.0), Vector2(70.0, 25.0), Vector2(73.0, 37.0),
            Vector2(62.0, 31.0), Vector2(54.0, 39.0), Vector2(45.0, 30.0),
            Vector2(36.0, 39.0), Vector2(31.0, 34.0)
        ], hair)
        _polygon([Vector2(28.0, 34.0), Vector2(34.0, 39.0), Vector2(30.0, 70.0), Vector2(23.0, 62.0)], hair)
        _polygon([Vector2(72.0, 34.0), Vector2(66.0, 39.0), Vector2(70.0, 70.0), Vector2(77.0, 62.0)], hair)
    else:
        _polygon([
            Vector2(27.0, 34.0), Vector2(30.0, 21.0), Vector2(40.0, 25.0),
            Vector2(48.0, 17.0), Vector2(55.0, 26.0), Vector2(68.0, 20.0),
            Vector2(73.0, 35.0), Vector2(62.0, 31.0), Vector2(55.0, 38.0),
            Vector2(47.0, 29.0), Vector2(38.0, 37.0), Vector2(32.0, 32.0)
        ], hair)
        _polygon([Vector2(27.0, 32.0), Vector2(32.0, 35.0), Vector2(30.0, 50.0), Vector2(25.0, 45.0)], hair)
        _polygon([Vector2(73.0, 32.0), Vector2(68.0, 35.0), Vector2(70.0, 50.0), Vector2(75.0, 45.0)], hair)

    for x in [40.0, 60.0]:
        _ellipse(Vector2(x, 46.0), Vector2(5.2, 6.5), Color.WHITE)
        _ellipse(Vector2(x, 47.0), Vector2(3.2, 4.8), eye)
        _ellipse(Vector2(x, 48.0), Vector2(1.5, 2.8), ink)
        draw_circle(Vector2(x - 1.2, 44.8), 1.2, Color.WHITE)
    _line(Vector2(35.0, 37.0), Vector2(44.0, 36.0), hair.darkened(0.15), 1.5)
    _line(Vector2(56.0, 36.0), Vector2(65.0, 37.0), hair.darkened(0.15), 1.5)
    _line(Vector2(50.0, 51.0), Vector2(48.0, 55.0), skin.darkened(0.18), 1.0)
    _line(Vector2(45.0, 61.0), Vector2(55.0, 61.0), Color("a85f6d"), 1.4)
    draw_circle(Vector2(34.0, 56.0), 2.2, Color(0.95, 0.55, 0.55, 0.22))
    draw_circle(Vector2(66.0, 56.0), 2.2, Color(0.95, 0.55, 0.55, 0.22))


func _ellipse(center: Vector2, radii: Vector2, color: Color, segments: int = 32) -> void:
    var points: PackedVector2Array = PackedVector2Array()
    for i in range(segments):
        var angle: float = TAU * float(i) / float(segments)
        points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
    draw_colored_polygon(points, color)


func _polygon(points: Array, color: Color) -> void:
    var packed: PackedVector2Array = PackedVector2Array()
    for point in points:
        packed.append(point)
    draw_colored_polygon(packed, color)


func _line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
    draw_line(from, to, color, width, true)
