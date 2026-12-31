class_name ControlBindings
extends RefCounted

const ACTIONS: Array[String] = ["accelerate", "brake", "slide", "steer_left", "steer_right", "reset", "menu"]
const EDITABLE_ACTIONS: Array[String] = ["accelerate", "brake", "slide", "steer_left", "steer_right", "reset"]
const DEFAULT_KEYS: Dictionary = {
    "accelerate": [KEY_W, KEY_UP],
    "brake": [KEY_S, KEY_DOWN],
    "slide": [KEY_SPACE],
    "steer_left": [KEY_A, KEY_LEFT],
    "steer_right": [KEY_D, KEY_RIGHT],
    "reset": [KEY_R],
    "menu": [KEY_ESCAPE],
}
const ACTION_LABELS: Dictionary = {
    "accelerate": "Accelerate",
    "brake": "Brake / reverse",
    "slide": "Slide",
    "steer_left": "Steer left",
    "steer_right": "Steer right",
    "reset": "Restart race",
    "menu": "Menu / back (fixed)",
}
const RESERVED_KEYS: Array[int] = [KEY_SHIFT, KEY_CTRL, KEY_ALT]

var save_path: String = "user://controls.cfg"
var _keys: Dictionary = {}


func _init() -> void:
    reset_defaults()


func reset_defaults() -> void:
    _keys = DEFAULT_KEYS.duplicate(true)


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
    return config.save(save_path)


func load_from_disk() -> void:
    reset_defaults()
    var config: ConfigFile = ConfigFile.new()
    if config.load(save_path) != OK:
        return

    var candidate: Dictionary = DEFAULT_KEYS.duplicate(true)
    var stored_brake: Variant = config.get_value("bindings", "brake", [])
    if not config.has_section_key("bindings", "slide") and stored_brake is Array and stored_brake.size() == 3:
        # Legacy brake slot three was the slide key. Preserve customized keys
        # while splitting service braking from the dedicated slide action.
        var legacy_keys: Array = []
        for value in stored_brake:
            if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
                legacy_keys.clear()
                break
            var key: int = int(value)
            if not is_valid_key(key):
                legacy_keys.clear()
                break
            legacy_keys.append(key)
        if legacy_keys.size() == 3:
            candidate["brake"] = [legacy_keys[0], legacy_keys[1]]
            candidate["slide"] = [legacy_keys[2]]

    for action in EDITABLE_ACTIONS:
        var stored: Variant = config.get_value("bindings", action, [])
        if not stored is Array:
            continue
        var expected: Array = candidate[action]
        if stored.size() != expected.size():
            continue
        var valid_keys: Array = []
        for value in stored:
            if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
                valid_keys.clear()
                break
            var key: int = int(value)
            if not is_valid_key(key):
                valid_keys.clear()
                break
            valid_keys.append(key)
        if valid_keys.size() == expected.size():
            candidate[action] = valid_keys

    if _has_conflicts(candidate):
        reset_defaults()
        return
    _keys = candidate


func _has_conflicts(bindings: Dictionary) -> bool:
    var seen: Dictionary = {}
    for action in ACTIONS:
        for key in bindings.get(action, []):
            if seen.has(key):
                return true
            seen[key] = action
    return false
