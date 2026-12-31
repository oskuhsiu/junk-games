extends RefCounted

const DRIVE_ACTIONS := MotionControls.THROTTLE_ACTIONS + [&"reverse", &"brake", &"steer_left", &"steer_right"]


static func cruise_action(car: ArcadeCar) -> StringName:
	return &"accelerate_third" if car.forward_gears == 5 else &"accelerate"


static func release() -> void:
	for action in DRIVE_ACTIONS:
		Input.action_release(action)
