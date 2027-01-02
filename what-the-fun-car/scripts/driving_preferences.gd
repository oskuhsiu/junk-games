class_name DrivingPreferences
extends RefCounted

enum GraphicsQuality { LOW, STANDARD, HIGH }
enum TrafficDensity { UNSET = -1, LOW, MEDIUM, HIGH }

const FRAME_LIMITS := [30, 45, 60, 0]
const FIELDS := {
	&"steering_sensitivity": {"default": 100, "min": 50, "max": 150, "step": 10},
	&"steering_deadzone": {"default": 0, "min": 0, "max": 12, "step": 1},
	&"pedal_height": {"default": 58, "min": 52, "max": 68, "step": 2},
	&"pedal_size": {"default": 100, "min": 75, "max": 125, "step": 5},
	&"pedal_opacity": {"default": 75, "min": 35, "max": 100, "step": 5},
	&"metro_rules": {"default": 0, "min": 0, "max": 1, "step": 1},
	&"metro_traffic": {"default": TrafficDensity.UNSET, "min": TrafficDensity.UNSET, "max": TrafficDensity.HIGH, "step": 1},
	&"camera_motion": {"default": 100, "min": 0, "max": 100, "step": 100},
	&"field_of_view": {"default": 0, "min": -15, "max": 20, "step": 5},
	&"effects_enabled": {"default": 1, "min": 0, "max": 1, "step": 1},
	&"effect_intensity": {"default": 100, "min": 0, "max": 100, "step": 10},
	&"graphics_quality": {"default": GraphicsQuality.STANDARD, "min": GraphicsQuality.LOW, "max": GraphicsQuality.HIGH, "step": 1},
	&"frame_limit": {"default": 3, "min": 0, "max": 3, "step": 1},
	&"hud_size": {"default": 0, "min": 0, "max": 1, "step": 1},
	&"audio_volume": {"default": 100, "min": 0, "max": 100, "step": 10},
	&"music_volume": {"default": 50, "min": 0, "max": 100, "step": 10},
	&"dynamic_music": {"default": 100, "min": 0, "max": 100, "step": 100},
	&"language": {"default": 0, "min": 0, "max": 2, "step": 1},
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
	if not record.has_section_key("driving", "camera_motion") and record.get_value("camera", "reduced_motion", false) == true:
		values[&"camera_motion"] = 0


func store_in(record: ConfigFile) -> void:
	for key: StringName in FIELDS:
		record.set_value("driving", key, values[key])


func traffic_density(delivery: bool = false) -> TrafficDensity:
	var selected := values[&"metro_traffic"]
	if selected == TrafficDensity.UNSET:
		return TrafficDensity.MEDIUM if delivery else TrafficDensity.LOW
	return selected as TrafficDensity


func effect_scale() -> float:
	return values[&"effect_intensity"] / 100.0 if values[&"effects_enabled"] == 1 else 0.0


func adjust(key: StringName, direction: int) -> void:
	var field: Dictionary = FIELDS[key]
	values[key] = clampi(values[key] + direction * int(field.step), field.min, field.max)
