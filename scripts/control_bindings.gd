class_name ControlBindings
extends RefCounted

const ACTIONS: Array[String] = ["accelerate", "brake", "steer_left", "steer_right", "reset", "advance_dialogue", "menu"]
const EDITABLE_ACTIONS: Array[String] = ["accelerate", "brake", "steer_left", "steer_right", "reset", "advance_dialogue"]
const DEFAULT_KEYS: Dictionary = {
    "accelerate": [KEY_W, KEY_UP],
    "brake": [KEY_S, KEY_DOWN, KEY_SPACE],
    "steer_left": [KEY_A, KEY_LEFT],
    "steer_right": [KEY_D, KEY_RIGHT],
    "reset": [KEY_R],
    "advance_dialogue": [KEY_ENTER],
    "menu": [KEY_ESCAPE],
}
const ACTION_LABELS: Dictionary = {
    "accelerate": "Accelerate",
    "brake": "Brake / reverse",
    "steer_left": "Steer left",
    "steer_right": "Steer right",
    "reset": "Restart race",
    "advance_dialogue": "Advance dialogue",
    "menu": "Menu / back (fixed)",
}
const RESERVED_KEYS: Array[int] = [KEY_SHIFT, KEY_CTRL, KEY_ALT]
const ADVANCE_FALLBACK_KEYS: Array[int] = [KEY_ENTER, KEY_E, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K, KEY_L, KEY_N, KEY_M, KEY_KP_ENTER]

var save_path: String = "user://controls.cfg"
var _keys: Dictionary = {}
var _show_alternative_story: bool = false


func _init() -> void:
    reset_defaults()


func reset_defaults() -> void:
    _keys = DEFAULT_KEYS.duplicate(true)
    _show_alternative_story = false


func is_alternative_story_visible() -> bool:
    return _show_alternative_story


func set_alternative_story_visible(value: bool) -> void:
    _show_alternative_story = value


func get_keys(action: String) -> Array:
    return _keys.get(action, []).duplicate()


func get_key(action: String, slot: int) -> int:
    return int(_keys[action][slot])


func get_slot_count(action: String) -> int:
    return _keys.get(action, []).size()


func get_action_label(action: String) -> String:
    return str(ACTION_LABELS.get(action, action))


func get_key_name(key: int) -> String:
    var key_name: String = OS.get_keycode_string(key)
    return key_name if not key_name.is_empty() else str(key)


func is_editable(action: String) -> bool:
    return EDITABLE_ACTIONS.has(action)


func is_valid_key(key: int) -> bool:
    if key <= 0 or key == KEY_ESCAPE or RESERVED_KEYS.has(key):
        return false
    return not OS.get_keycode_string(key).is_empty()


func get_key_owner(key: int, exclude_action: String = "", exclude_slot: int = -1) -> String:
    for action in ACTIONS:
        var keys: Array = _keys.get(action, [])
        for slot in range(keys.size()):
            if action == exclude_action and slot == exclude_slot:
                continue
            if int(keys[slot]) == key:
                return action
    return ""


func set_key(action: String, slot: int, key: int) -> bool:
    if not is_editable(action) or not is_valid_key(key):
        return false
    if not _keys.has(action) or slot < 0 or slot >= _keys[action].size():
        return false
    if not get_key_owner(key, action, slot).is_empty():
        return false
    var keys: Array = _keys[action]
    keys[slot] = key
    _keys[action] = keys
    return true


func save_to_disk() -> Error:
    var config: ConfigFile = ConfigFile.new()
    for action in ACTIONS:
        config.set_value("bindings", action, get_keys(action))
    config.set_value("story", "show_alternative", _show_alternative_story)
    return config.save(save_path)


func load_from_disk() -> void:
    reset_defaults()
    var config: ConfigFile = ConfigFile.new()
    if config.load(save_path) != OK:
        return

    var stored_story_visibility: Variant = config.get_value("story", "show_alternative", false)
    if typeof(stored_story_visibility) == TYPE_BOOL:
        _show_alternative_story = stored_story_visibility

    var candidate: Dictionary = DEFAULT_KEYS.duplicate(true)
    var has_valid_advance: bool = false
    var stored_brake: Variant = config.get_value("bindings", "brake", [])
    var stored_slide: Variant = config.get_value("bindings", "slide", [])
    if config.has_section_key("bindings", "slide"):
        # The removed Slide action used two brake keys plus one Slide key.
        # Preserve those customized keys as three ordinary brake/reverse keys.
        var previous_brake: Array = _validated_keys(stored_brake, 2)
        var previous_slide: Array = _validated_keys(stored_slide, 1)
        if previous_brake.size() == 2 and previous_slide.size() == 1:
            candidate["brake"] = previous_brake + previous_slide

    for action in EDITABLE_ACTIONS:
        var expected: Array = candidate[action]
        var stored: Variant = config.get_value("bindings", action, [])
        var valid_keys: Array = _validated_keys(stored, expected.size())
        if valid_keys.size() == expected.size():
            candidate[action] = valid_keys
            if action == "advance_dialogue":
                has_valid_advance = true

    if _has_conflicts(candidate) and not has_valid_advance:
        _use_available_advance_key(candidate)
    if _has_conflicts(candidate):
        # Invalid key bindings must not discard an otherwise valid story preference.
        _keys = DEFAULT_KEYS.duplicate(true)
        return
    _keys = candidate


func _use_available_advance_key(bindings: Dictionary) -> void:
    var used: Dictionary = {}
    for action in ACTIONS:
        if action == "advance_dialogue":
            continue
        for key in bindings.get(action, []):
            used[key] = true
    for key in ADVANCE_FALLBACK_KEYS:
        if not used.has(key):
            bindings["advance_dialogue"] = [key]
            return


func _validated_keys(value: Variant, expected_size: int) -> Array:
    if not value is Array or value.size() != expected_size:
        return []
    var keys: Array = []
    for item in value:
        if typeof(item) != TYPE_INT and typeof(item) != TYPE_FLOAT:
            return []
        var key: int = int(item)
        if not is_valid_key(key):
            return []
        keys.append(key)
    return keys


func _has_conflicts(bindings: Dictionary) -> bool:
    var seen: Dictionary = {}
    for action in ACTIONS:
        for key in bindings.get(action, []):
            if seen.has(key):
                return true
            seen[key] = action
    return false
