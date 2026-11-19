class_name DrivingPreferences
extends RefCounted

const FIELDS := {
	&"steering_sensitivity": {"default": 100, "min": 50, "max": 150, "step": 10},
	&"steering_deadzone": {"default": 2, "min": 0, "max": 12, "step": 1},
	&"pedal_height": {"default": 58, "min": 52, "max": 68, "step": 2},
	&"pedal_size": {"default": 100, "min": 75, "max": 125, "step": 5},
	&"pedal_opacity": {"default": 75, "min": 35, "max": 100, "step": 5},
}

var values: Dictionary[StringName, int]


func _init() -> void:
	reset()


func reset() -> void:
	for key: StringName in FIELDS:
		values[key] = FIELDS[key].default


func load_from(record: ConfigFile) -> void:
	for key: StringName in FIELDS:
		var field: Dictionary = FIELDS[key]
		var saved: Variant = record.get_value("driving", key, field.default)
		values[key] = clampi(saved, field.min, field.max) if saved is int else field.default


func store_in(record: ConfigFile) -> void:
	for key: StringName in FIELDS:
		record.set_value("driving", key, values[key])


func adjust(key: StringName, direction: int) -> void:
	var field: Dictionary = FIELDS[key]
	values[key] = clampi(values[key] + direction * int(field.step), field.min, field.max)
