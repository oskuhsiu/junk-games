class_name DrivingScore
extends Node

var _garage := AudioStreamPlayer.new()
var _drive := AudioStreamPlayer.new()
var _arrangement := AudioStreamSynchronized.new()
var _dynamic := true
var _energy := 0.0
var _context := &"silent"
var _transition := 0.0


func _ready() -> void:
	_garage.stream = preload("res://assets/audio/music/pier_lights.ogg")
	_arrangement.stream_count = 2
	_arrangement.set_sync_stream(0, preload("res://assets/audio/music/open_coast.ogg"))
	_arrangement.set_sync_stream(1, preload("res://assets/audio/music/overdrive.ogg"))
	_arrangement.set_sync_stream_volume(1, -80.0)
	_drive.stream = _arrangement
	for player in [_garage, _drive]:
		player.bus = &"Music"
		player.volume_linear = 0.0
		add_child(player)


func configure(volume: float, dynamic: bool) -> void:
	_dynamic = dynamic
	var bus := AudioServer.get_bus_index(&"Music")
	AudioServer.set_bus_mute(bus, volume == 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))


func update_score(context: StringName, intensity: float, delta: float) -> void:
	if context != _context:
		_context = context
		for player in [_garage, _drive]:
			player.stream_paused = context == &"paused"
		match context:
			&"silent":
				_garage.stop()
				_drive.stop()
				_transition = 0.0
				_energy = 0.0
			&"garage":
				if not _garage.playing:
					_garage.play()
			&"drive":
				if not _drive.playing:
					_drive.play()
	if context == &"paused" or context == &"silent":
		return
	var driving := context == &"drive"
	_transition = move_toward(_transition, float(driving), delta * 1.35)
	_garage.volume_linear = 0.75 * cos(_transition * PI / 2.0)
	_drive.volume_linear = 0.63 * sin(_transition * PI / 2.0)
	if _transition == 1.0 and _garage.playing:
		_garage.stop()
	if _transition == 0.0 and _drive.playing:
		_drive.stop()
	var target := smoothstep(0.05, 0.92, intensity) if driving and _dynamic else 0.0
	_energy = move_toward(_energy, target, delta * 0.88)
	_arrangement.set_sync_stream_volume(1, linear_to_db(maxf(_energy, 0.0001)))
