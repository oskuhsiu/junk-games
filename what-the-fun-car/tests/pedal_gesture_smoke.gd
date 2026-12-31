extends SceneTree

const DECK_START := Vector3(0.0, 30.75, 0.0)
const GAS := 3
const BRAKE := 8

var game: RacingGame
var failures := 0
var gas: TouchScreenButton
var brake: TouchScreenButton


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = "res://build/pedal-smoke-%d.cfg" % OS.get_process_id()
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	root.add_child(game)
	await process_frame
	gas = game.hud._accelerator
	brake = game.hud._brake
	game.hud.start_requested.emit()
	await physics_frame
	for button: Button in game.hud.find_children("*", "Button", true, false):
		_check(not button.text.begins_with("GEAR "), "The separate gear selector is absent")
	for size_percent: int in [75, 125]:
		var preferences := DrivingPreferences.new()
		preferences.values[&"pedal_size"] = size_percent
		preferences.values[&"pedal_height"] = 68 if size_percent == 125 else 52
		game.hud.preferences_applied.emit(preferences)
		for inverted: bool in [false, true]:
			Input.set_gravity(Vector3.UP * (9.81 if inverted else -9.81))
			await process_frame
			await process_frame
			_check(is_equal_approx(game.hud.rotation, PI if inverted else 0.0) and is_equal_approx(gas.scale.y, size_percent / 100.0), "Requested pedal size and orientation reached the layout")
			_verify_gestures()
	Input.set_gravity(Vector3.DOWN * 9.81)
	await process_frame
	Input.set_gravity(Vector3.ZERO)
	_verify_reset()
	var deck := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(3000, 0.5, 12000)
	collision.shape = slab
	deck.add_child(collision)
	deck.position = DECK_START - Vector3.UP
	root.add_child(deck)
	await _verify_speed()
	var turn := await _measure_turn(65.0, 0.65, true)
	var unbraked := await _measure_turn(65.0, 0.65, false)
	var straight := await _measure_turn(65.0, 0.0, true)
	var slow := await _measure_turn(13.0, 0.65, true)
	_check(turn.slip > unbraked.slip + 4.0 and turn.slip > straight.slip + 4.0 and turn.slip > slow.slip + 4.0, "Tapping and releasing the brake in a fast turn produces additional measured sideslip")
	_check(turn.drift_frames >= 16 and turn.marks > 0 and turn.smoke and turn.hud and turn.audio_db > -45.0, "Sustained post-release slide produces tire marks, smoke, DRIFT and skid audio")
	_check(straight.drift_frames == 0 and slow.drift_frames == 0, "Straight and slow taps stay under the drift threshold")
	_check(turn.recovered and turn.recovery_slip < 3.0, "Straightening restores grip and clears drift feedback")
	DirAccess.remove_absolute(game.record_path)
	game.queue_free()
	deck.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("%s pedal gestures, speed caps, direction changes and brake-release drift (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)


func _verify_gestures() -> void:
	var center := _point(gas)
	var b := _point(brake)
	_touch(GAS, center, true)
	_state(1.0, 1, 0.0, "Touch engages first gear")
	_drag(GAS, _point(gas, -0.20))
	_state(1.0, 1, 0.0, "Small movement stays in normal drive")
	_drag(GAS, _point(gas, -0.30))
	_state(1.0, 2, 0.0, "First upward threshold selects second gear")
	_touch(BRAKE, b, true)
	_drag(BRAKE, _point(gas, 0.35))
	_state(1.0, 2, 1.0, "The brake finger cannot change the accelerator finger's tier")
	_drag(GAS, _point(gas, -0.55))
	_state(1.0, 3, 1.0, "Third gear remains selectable with the brake held")
	_drag(GAS, _point(gas, -0.75))
	_state(1.0, 4, 1.0, "Fourth gear remains selectable with the brake held")
	_drag(GAS, _point(gas, -0.90))
	_state(1.0, 5, 1.0, "A full upward slide selects fifth gear")
	_drag(GAS, _point(gas, -1.7))
	_state(1.0, 5, 1.0, "The accelerator retains the finger outside its hit area")
	_touch(BRAKE, b, false)
	_state(1.0, 5, 0.0, "Releasing brake preserves maximum drive")
	_drag(GAS, _point(gas, -0.30))
	_state(1.0, 2, 0.0, "Sliding back down selects second gear without lifting")
	_drag(GAS, _point(gas, 0.35))
	_state(-1.0, 1, 0.0, "Downward movement selects reverse during the same contact")
	_touch(BRAKE, b, true)
	_touch(GAS, Vector2(-500, -500), false)
	_state(0.0, 1, 1.0, "Releasing outside clears reverse and preserves the brake")
	_touch(BRAKE, b, false)
	_touch(GAS, center, true)
	_state(1.0, 1, 0.0, "A new touch starts forward")
	_drag(GAS, _point(gas, 0.4))
	_touch(GAS, center, false, true)
	_state(0.0, 1, 0.0, "Canceled contact clears direction")


func _verify_reset() -> void:
	for pause_first: bool in [true, false]:
		_touch(GAS, _point(gas), true)
		_drag(GAS, _point(gas, 0.4))
		_touch(BRAKE, _point(brake), true)
		_state(-1.0, 1, 1.0, "Both fingers are active before leaving the attempt")
		if pause_first:
			game.hud.pause_requested.emit()
			_state(0.0, 1, 0.0, "Pausing clears both held pedals")
			game.hud.start_requested.emit()
		else:
			game.hud.restart_requested.emit()
		_drag(GAS, _point(gas, -0.75))
		_state(0.0, 1, 0.0, "Resume and restart clear both pedals and ignore a stale drag")
		_touch(GAS, _point(gas), false)
		_touch(BRAKE, _point(brake), false)


func _verify_speed() -> void:
	game.car.reset_to(Transform3D(Basis.IDENTITY, DECK_START))
	await _ticks(40)
	_touch(GAS, _point(gas), true)
	var caps: Array[float] = []
	for offset: float in [0.0, -0.35, -0.55, -0.75, -0.95]:
		_drag(GAS, _point(gas, offset))
		await _ticks(1200)
		var sample := game.car.speed_kph
		await _ticks(60)
		caps.append(game.car.speed_kph)
		_check(absf(game.car.speed_kph - sample) < 1.0 and game.car.grounded, "Each tier reaches a stable road speed")
	for index in caps.size():
		_check(absf(caps[index] - 29.0 * (index + 1)) < 1.0, "Pickup D%d reaches its road speed" % (index + 1))
	_drag(GAS, _point(gas, 0.5))
	var closest_to_stop := INF
	for frame in 1200:
		await physics_frame
		closest_to_stop = minf(closest_to_stop, absf(_forward_kph()))
	var reverse_kph := _forward_kph()
	_check(closest_to_stop < 2.0 and reverse_kph < -15.0, "From maximum speed the reverse gesture slows through zero and exceeds the former 12 km/h reverse cap")
	_drag(GAS, _point(gas, 0.0))
	var reverse_to_forward := INF
	for frame in 360:
		await physics_frame
		reverse_to_forward = minf(reverse_to_forward, absf(_forward_kph()))
	_check(reverse_to_forward < 2.0 and _forward_kph() > 15.0, "Returning the held contact to normal slows reverse through zero and accelerates forward")
	_touch(GAS, _point(gas), false)
	print("SPEED pickup stable km/h=%s reverse=%.2f closest to rest=%.2f/%.2f km/h" % [caps, reverse_kph, closest_to_stop, reverse_to_forward])


func _measure_turn(entry_kph: float, steering: float, tap: bool) -> Dictionary:
	game.car.reset_to(game.track.get_spawn_transform())
	await _ticks(40)
	_touch(GAS, _point(gas), true)
	_drag(GAS, _point(gas, -0.55))
	for frame in 600:
		await physics_frame
		if game.car.speed_kph >= entry_kph:
			break
	var entry := game.car.speed_kph
	_check(absf(entry - entry_kph) < 2.0, "Paired manoeuvre reaches its prescribed entry speed")
	if steering > 0.0:
		Input.action_press("steer_right", steering)
	if tap:
		_touch(BRAKE, _point(brake), true)
	await _ticks(6)
	if tap:
		_touch(BRAKE, _point(brake), false)
	var marks := game.car._skid_marks.visible_instance_count
	var result := {"entry": entry, "steering": steering, "tap": tap, "slip": 0.0, "drift_frames": 0, "marks": 0, "smoke": false, "hud": false, "audio_db": -80.0}
	for frame in 32:
		await physics_frame
		var velocity := game.car.linear_velocity.slide(Vector3.UP)
		var slip := absf(rad_to_deg(atan2(velocity.dot(game.car.global_basis.x), velocity.dot(-game.car.global_basis.z))))
		result.slip = maxf(result.slip, slip)
		if game.car.drift_strength > 0.2:
			result.drift_frames += 1
		result.hud = result.hud or game.hud._drift.is_visible_in_tree()
		result.smoke = result.smoke or game.car._smoke[0].emitting
		if game.audio._skid.playing:
			result.audio_db = maxf(result.audio_db, game.audio._skid.volume_db)
	result.marks = game.car._skid_marks.visible_instance_count - marks
	Input.action_release("steer_right")
	_touch(GAS, _point(gas), false)
	result.grip_recovery_ticks = -1
	for frame in 150:
		await physics_frame
		if result.grip_recovery_ticks == -1 and absf(rad_to_deg(game.car.slip_angle)) < 3.0 and game.car.drift_strength < 0.08:
			result.grip_recovery_ticks = frame + 1
	result.recovery_slip = absf(rad_to_deg(game.car.slip_angle))
	result.recovered = game.car.grounded and game.car.drift_strength < 0.08 and not game.hud._drift.is_visible_in_tree() and not game.car._smoke[0].emitting and not game.audio._skid.playing
	print("TURN %s" % JSON.stringify(result))
	return result


func _state(throttle: float, tier: int, brake_amount: float, description: String) -> void:
	game.controls.sample(0.0)
	_check(is_equal_approx(game.controls.throttle, throttle) and game.controls.drive_tier == tier and is_equal_approx(game.controls.brake, brake_amount), description)
	if throttle > 0.0:
		_check(game.hud._accelerator_caption.text == "D%d" % tier, "Pedal shows the selected gear")


func _point(pedal: TouchScreenButton, height_offset: float = 0.0) -> Vector2:
	var size := pedal.texture_normal.get_size()
	return pedal.get_global_transform_with_canvas() * (size * Vector2(0.5, 0.5 + height_offset))


func _touch(index: int, point: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)


func _drag(index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	root.push_input(event, true)


func _forward_kph() -> float:
	return game.car.linear_velocity.dot(-game.car.global_basis.z) * 3.6


func _ticks(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
