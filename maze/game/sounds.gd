extends Node

@onready var tab := _voice(preload("res://art/sounds/tab.wav"))
@onready var unfold := _voice(preload("res://art/sounds/unfold.wav"))
@onready var flip := _voice(preload("res://art/sounds/map.wav"))
@onready var tunnel := _voice(preload("res://art/sounds/tunnel.wav"))
@onready var sniff := _voice(preload("res://art/sounds/sniff.wav"))
@onready var ring := _voice(preload("res://art/sounds/ring.wav"))
@onready var stamp_pad := _voice(preload("res://art/sounds/stamp_pad.wav"))
@onready var ink := _voice(preload("res://art/sounds/ink.wav"))
@onready var chip := _voice(preload("res://art/sounds/chip.wav"))
@onready var parcel := _voice(preload("res://art/sounds/parcel.wav"))
@onready var tear := _voice(preload("res://art/sounds/tear.wav"))
@onready var gate := _voice(preload("res://art/sounds/gate.wav"))
@onready var warning := _voice(preload("res://art/sounds/warning.wav"))
@onready var crunch := _voice(preload("res://art/sounds/crunch.wav"))
@onready var depart := _voice(preload("res://art/sounds/depart.wav"))
@onready var _knock := _voice(preload("res://art/sounds/knock.wav"))
@onready var _paws: Array[AudioStreamPlayer] = [
	_voice(preload("res://art/sounds/paw_1.wav")),
	_voice(preload("res://art/sounds/paw_2.wav")),
	_voice(preload("res://art/sounds/paw_3.wav")),
	_voice(preload("res://art/sounds/paw_4.wav")),
]

var _variation := RandomNumberGenerator.new()
var _paw := 0
var _until_brush := 0.68
var _touching := false

func _voice(clip: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = clip
	add_child(player)
	return player

func travel(distance: float, contact: bool, close: bool) -> void:
	if contact and not _touching and not _knock.playing:
		_knock.volume_db = -4.0 if distance > 0.01 else 0.0
		_knock.pitch_scale = _variation.randf_range(0.93, 1.06)
		_knock.play()
	_touching = contact
	_until_brush -= distance
	if _until_brush <= 0:
		_paw = (_paw + _variation.randi_range(1, _paws.size() - 1)) % _paws.size()
		var brush := _paws[_paw]
		brush.volume_db = _variation.randf_range(-5.0, -1.0) if close else _variation.randf_range(-10.0, -6.0)
		brush.play()
		_until_brush = _variation.randf_range(1.1, 2.4)

func silence() -> void:
	for voice: AudioStreamPlayer in get_children():
		voice.stop()
	_touching = false
	_until_brush = _variation.randf_range(0.55, 1.25)
