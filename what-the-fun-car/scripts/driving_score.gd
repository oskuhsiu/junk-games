class_name DrivingScore
extends Node

const GARAGE := preload("res://assets/audio/music/sea_glass_garage.ogg")
const ROAD := preload("res://assets/audio/music/sea_glass_road.ogg")
const MOMENTUM := preload("res://assets/audio/music/sea_glass_momentum.ogg")

var _garage := AudioStreamPlayer.new()
var _drive := AudioStreamPlayer.new()
var _road_mix := AudioStreamSynchronized.new()
var _adaptive := true
var _momentum_gain := 0.0
var _context: StringName = &"silent"


func _ready() -> void:
	_road_mix.stream_count = 2
	_road_mix.set_sync_stream(0, ROAD)
	_road_mix.set_sync_stream(1, MOMENTUM)
	_road_mix.set_sync_stream_volume(1, -80.0)
	_garage.stream = GARAGE
	_drive.stream = _road_mix
	for player: AudioStreamPlayer in [_garage, _drive]:
		player.bus = &"Music"
		player.volume_linear = 0.0
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(player)


func configure(volume: float, adaptive: bool) -> void:
	_adaptive = adaptive
	var index := AudioServer.get_bus_index(&"Music")
	AudioServer.set_bus_mute(index, volume <= 0.0)
	if volume > 0.0:
		AudioServer.set_bus_volume_linear(index, volume)


func update_score(context: StringName, intensity: float, delta: float) -> void:
	if context != _context:
		_context = context
		for player: AudioStreamPlayer in [_garage, _drive]:
			player.stream_paused = context == &"paused"
			if context == &"silent":
				player.stop()
				player.volume_linear = 0.0
		if context == &"garage" and not _garage.playing:
			_garage.play()
		if context == &"drive" and not _drive.playing:
			_momentum_gain = 0.0
			_road_mix.set_sync_stream_volume(1, -80.0)
			_drive.play()
	if context == &"paused" or context == &"silent":
		return
	_fade(_garage, context == &"garage", delta)
	_fade(_drive, context == &"drive", delta)
	if _drive.playing:
		var target := smoothstep(0.2, 0.9, intensity) if _adaptive else 0.0
		_momentum_gain = move_toward(_momentum_gain, target, delta * 1.5)
		_road_mix.set_sync_stream_volume(1, linear_to_db(maxf(_momentum_gain, 0.0001)))


func _fade(player: AudioStreamPlayer, active: bool, delta: float) -> void:
	if player.playing:
		player.volume_linear = move_toward(player.volume_linear, 1.0 if active else 0.0, delta * 2.0)
		if not active and player.volume_linear <= 0.0:
			player.stop()
