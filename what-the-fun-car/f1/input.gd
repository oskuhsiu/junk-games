extends MotionControls

const SECTION := "f1_controls"
const FIELDS := {
	&"pedal_height": DrivingPreferences.FIELDS[&"pedal_height"],
	&"pedal_size": DrivingPreferences.FIELDS[&"pedal_size"],
	&"pedal_opacity": DrivingPreferences.FIELDS[&"pedal_opacity"],
	&"inset": {"default": 0, "min": 0, "max": 6, "step": 1}
}

var layout: Dictionary[StringName, int] = {}
var automatic := true
var boost_held: bool:
	get:
		return _pressed.get(KEY_B, false) or _contacts.values().has("boost")
var wing_held: bool:
	get:
		return _pressed.get(KEY_F, false) or _contacts.values().has("wing")
var areas: Dictionary[String, Rect2] = {}
var _contacts: Dictionary[int, String] = {}
var _pressed: Dictionary[int, bool] = {}
var _travel := {"gas": 0.0, "brake": 0.0}
var _shift := 0
var _reverse := false
var _shift_finger := -1
var _reverse_finger := -1
var _key_steer := 0.0
var _key_gas := 0.0
var _key_brake := 0.0


func load_layout(record: ConfigFile, preferences: DrivingPreferences) -> void:
	for key: StringName in FIELDS:
		var field: Dictionary = FIELDS[key]
		var fallback := 0 if key == &"inset" else preferences.values[key]
		var saved: Variant = record.get_value(SECTION, key, fallback)
		layout[key] = clampi(saved, field.min, field.max) if saved is int else fallback


func steering_for_angle(relative: float, _sensitivity: float, deadzone: float) -> float:
	var t := clampf((absf(relative) - deadzone) / (FULL_LOCK_ANGLE - deadzone), 0.0, 1.0)
	return signf(relative) * (0.35 * t + 0.65 * t * t * t)


func handle(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		set_gamepad_axis(event)
	elif event is InputEventKey and not event.echo:
		_pressed[event.keycode] = event.pressed
		if event.pressed:
			match event.keycode:
				KEY_E, KEY_Q:
					_shift = 1 if event.keycode == KEY_E else -1
					_shift_finger = -1
				KEY_R:
					_reverse = true
					_reverse_finger = -1
	elif event is InputEventScreenTouch:
		if event.canceled:
			if _shift_finger == event.index:
				_shift = 0
			if _reverse_finger == event.index:
				_reverse = false
		if _contacts.has(event.index):
			var previous := _contacts[event.index]
			if previous in _travel:
				_travel[previous] = 0.0
			_contacts.erase(event.index)
		if event.pressed and not event.canceled:
			for action in areas:
				if areas[action].has_point(event.position) and not _contacts.values().has(action):
					_contacts[event.index] = action
					match action:
						"up", "down":
							_shift = 1 if action == "up" else -1
							_shift_finger = event.index
						"reverse":
							_reverse = true
							_reverse_finger = event.index
						"gas", "brake": _pedal(action, event.position.y)
					break
	elif event is InputEventScreenDrag and _contacts.has(event.index):
		var action := _contacts[event.index]
		if action in _travel:
			_pedal(action, event.position.y)


func _pedal(action: String, y: float) -> void:
	var area := areas[action]
	_travel[action] = clampf((area.end.y - y) / area.size.y, 0.0, 1.0)


func command(delta: float) -> Dictionary:
	sample_gravity(Input.get_gravity(), OS.has_feature("ios"))
	var axis := float(_pressed.get(KEY_D, false)) - float(_pressed.get(KEY_A, false))
	_key_steer = move_toward(_key_steer, axis, delta * (4.0 if axis == 0 else 1.85))
	_key_gas = move_toward(_key_gas, float(_pressed.get(KEY_W, false)), delta * 3.5)
	_key_brake = move_toward(_key_brake, float(_pressed.get(KEY_SPACE, false)), delta * 6.0)
	if not device_active:
		steering = _key_steer if _key_steer else steering_for_angle(_gamepad_steering * FULL_LOCK_ANGLE, 1.0, 0.0)
	throttle = maxf(_key_gas, maxf(_gamepad_throttle, _travel.gas))
	brake = maxf(_key_brake, maxf(_gamepad_brake, _travel.brake))
	var result := {"steer": steering, "throttle": throttle, "brake": brake, "shift": _shift,
		"reverse": _reverse, "automatic": automatic,
		"boost": boost_held, "wing": wing_held}
	_shift = 0
	_reverse = false
	return result


func clear() -> void:
	clear_gamepad()
	_contacts.clear()
	_pressed.clear()
	_shift = 0
	_reverse = false
	_travel.gas = 0.0
	_travel.brake = 0.0
	_key_steer = 0.0
	_key_gas = 0.0
	_key_brake = 0.0
	throttle = 0.0
	brake = 0.0
	steering = 0.0
