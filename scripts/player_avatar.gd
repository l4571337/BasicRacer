class_name PlayerAvatar
extends RefCounted

enum Type { FEMALE }

const ADULT_AGE: int = 21


static func get_display_name(_type: int) -> String:
    return "Female"


static func get_suit_color(_type: int) -> Color:
    return Color("2f6fb3")


static func get_accent_color(_type: int) -> Color:
    return Color("f2c14e")


static func get_hair_color(_type: int) -> Color:
    return Color("3b235d")


static func get_eye_color(_type: int) -> Color:
    return Color("d8a83e")


static func get_skin_color(_type: int) -> Color:
    return Color("f4d2b8")
