class_name PlayerAvatar
extends RefCounted

enum Type { MALE, FEMALE }

const ADULT_AGE: int = 21


static func get_display_name(type: int) -> String:
    return "Female" if type == Type.FEMALE else "Male"


static func get_suit_color(type: int) -> Color:
    return Color("2f6fb3") if type == Type.FEMALE else Color("d94b3d")


static func get_accent_color(type: int) -> Color:
    return Color("f2c14e") if type == Type.FEMALE else Color("f4f4f4")


static func get_hair_color(type: int) -> Color:
    return Color("6a3d8f") if type == Type.FEMALE else Color("202b45")


static func get_eye_color(type: int) -> Color:
    return Color("8f5fbf") if type == Type.FEMALE else Color("4f8fdf")


static func get_skin_color(type: int) -> Color:
    return Color("f4d2b8") if type == Type.FEMALE else Color("f2c9a5")
