extends "res://f1/session.gd"

var rescues := 0
var waiting := false


func player_command(delta: float) -> Dictionary:
	if not race or race.countdown > 0.0 or snapshots[0].is_empty():
		return controls.command(delta)
	var command := traffic[0].command(snapshots, delta)
	if waiting:
		command.brake = 1.0
		command.throttle = 0.0
	return command


func rescue(id := 0) -> void:
	rescues += 1
	super.rescue(id)
