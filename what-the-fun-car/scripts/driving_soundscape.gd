class_name DrivingSoundscape
extends Node

const TRUCK := preload("res://assets/audio/world/truck_diesel.wav")
const PLACES := {
	&"port_alder": preload("res://assets/audio/world/port_alder_waterfront.ogg"),
	&"metro_city": preload("res://assets/audio/world/metro_city_ambience.ogg"),
	&"sunlit_room": preload("res://assets/audio/world/sunlit_room_ambience.ogg"),
	&"pine_pass": preload("res://assets/audio/world/pine_pass_forest.ogg"),
	&"copper_basin": preload("res://assets/audio/world/copper_basin_quarry.ogg"),
}

var _bed := AudioStreamPlayer.new()


func _ready() -> void:
	_bed.volume_linear = 0.0
	add_child(_bed)


func update_destination(destination: StringName, delta: float) -> void:
	if destination == &"":
		if _bed.playing:
			_bed.stop()
			_bed.volume_linear = 0.0
		return
	if _bed.stream != PLACES[destination]:
		_bed.stream = PLACES[destination]
		_bed.volume_linear = 0.0
	if not _bed.playing:
		_bed.play()
	_bed.volume_linear = move_toward(_bed.volume_linear, 0.24, delta * 0.43)
