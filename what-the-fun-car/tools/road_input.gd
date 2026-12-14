extends RefCounted

const DRIVE_ACTIONS: Array[StringName] = [&"accelerate", &"accelerate_fast", &"accelerate_max", &"reverse", &"brake", &"steer_left", &"steer_right"]


static func release() -> void:
	for action in DRIVE_ACTIONS:
		Input.action_release(action)
