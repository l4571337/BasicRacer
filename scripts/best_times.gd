class_name BestTimes
extends RefCounted

const SAVE_PATH: String = "user://best_times.cfg"
const MAX_TIMES: int = 5
const CURRENT_SECTION: String = "times_v3"
const LEGACY_SECTION: String = "times_v2"

var storage_path: String
var persistent: bool
var _times: Dictionary = {}


func _init(path: String = SAVE_PATH, load_persistent: bool = true) -> void:
    storage_path = path
    persistent = load_persistent
    if persistent:
        load_times()


func record_lap(track_type: int, seconds: float) -> void:
    if seconds <= 0.0:
        return

    if not _times.has(track_type):
        _times[track_type] = []

    var times: Array = _times[track_type]
    times.append(seconds)
    times.sort()
    if times.size() > MAX_TIMES:
        times.resize(MAX_TIMES)
    _times[track_type] = times

    if persistent:
        save_times()


func get_times(track_type: int) -> Array:
    return _times.get(track_type, []).duplicate()


func get_best_time(track_type: int) -> float:
    var times: Array = get_times(track_type)
    if times.is_empty():
        return 0.0
    return float(times[0])


func load_times() -> void:
    var config: ConfigFile = ConfigFile.new()
    if config.load(storage_path) != OK:
        return

    # times_v2 belongs to the old layouts. Keep it untouched on disk, but do
    # not present those incomparable laps as records for the redesigned tracks.
    _times.clear()
    for track_type in range(RaceTrack.TRACK_COUNT):
        var saved_value: Variant = config.get_value(CURRENT_SECTION, str(track_type), [])
        if not saved_value is Array:
            continue

        var valid_times: Array = []
        for value in saved_value:
            var value_type: int = typeof(value)
            if value_type != TYPE_FLOAT and value_type != TYPE_INT:
                continue
            var seconds: float = float(value)
            if seconds > 0.0:
                valid_times.append(seconds)

        valid_times.sort()
        if valid_times.size() > MAX_TIMES:
            valid_times.resize(MAX_TIMES)
        _times[track_type] = valid_times


func save_times() -> void:
    var config: ConfigFile = ConfigFile.new()
    if FileAccess.file_exists(storage_path):
        var load_error: Error = config.load(storage_path)
        if load_error != OK:
            # Never replace an unreadable save and destroy the user's old records.
            push_warning("Could not preserve existing best times; save cancelled: " + error_string(load_error))
            return
    for track_type in range(RaceTrack.TRACK_COUNT):
        config.set_value(CURRENT_SECTION, str(track_type), get_times(track_type))

    var error: Error = config.save(storage_path)
    if error != OK:
        push_warning("Could not save best times: " + error_string(error))


static func format_time(seconds: float) -> String:
    var total_milliseconds: int = roundi(maxf(seconds, 0.0) * 1000.0)
    var minutes: int = floori(float(total_milliseconds) / 60000.0)
    var remainder: int = total_milliseconds % 60000
    var seconds_part: int = floori(float(remainder) / 1000.0)
    var milliseconds: int = remainder % 1000
    return "%d:%02d.%03d" % [minutes, seconds_part, milliseconds]
