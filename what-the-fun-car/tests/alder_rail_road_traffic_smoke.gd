extends SceneTree

const Road := preload("res://scripts/alder_rail_drive.gd")
const Crossings := preload("res://scripts/alder_rail_crossings.gd")
const PASS_FRAMES := 1200

var game: RacingGame
var road: Road
var crossing: Node3D
var signals: Dictionary
var locomotive: AnimatableBody3D
var coach: AnimatableBody3D
var contacts: Array[PhysicsBody3D] = []
var impacts: Dictionary[PhysicsBody3D, float] = {}
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = OS.get_temp_dir().path_join("alder-rail-road-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	await process_frame
	game.hud._free_drive_button.pressed.emit()
	var button := game.hud._pages["free_drive_select"].get_node("AlderValeRailway") as Button
	_tap(button)
	road = game.track as Road
	_check(road != null and game.running and game.free_drive, "Touching the Free Drive map enters Alder Vale in a road vehicle")
	if road == null:
		quit(1)
		return
	crossing = road.get_node("LevelCrossings/OrchardLane")
	for state in road.crossings.crossings:
		if state.root == crossing:
			signals = state
	locomotive = road.stock.locomotive.get_node("RoadCollision")
	coach = road.stock.coach.get_node("RoadCollision")
	game.car.body_entered.connect(func(body: Node) -> void:
		if body in [locomotive, coach]:
			contacts.append(body))
	game.car.free_drive_impact.connect(func(body: PhysicsBody3D, strength: float, _normal: Vector3) -> void:
		if body in [locomotive, coach]:
			impacts[body] = strength / game.car.mass)
	var initial := _rail_state()
	await _wait_at_crossing()
	_key(KEY_R, true)
	_key(KEY_R, false)
	_check(game.running and _rail_state() == initial and game.car.damage == 0.0, "Road restart restores the original train, wheels, lamps and arms")
	await _hit_train(locomotive)
	await _restart()
	await _hit_train(coach)
	await _restart()
	await _verify_vertical_separation()
	await _verify_garage_railway()
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Alder Vale road traffic: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _wait_at_crossing() -> void:
	await _frames(35)
	_key(KEY_W, true)
	for frame in 240:
		await physics_frame
		if crossing.to_local(game.car.global_position).x > -24.0:
			break
	_key(KEY_W, false)
	_key(KEY_SPACE, true)
	await _frames(45)
	_key(KEY_SPACE, false)
	var parked := crossing.to_local(game.car.global_position)
	_check(game.car.grounded and parked.x > -26.0 and parked.x < -13.0 and absf(parked.z) < 3.0 and game.car.speed_kph < 1.0, "Keyboard driving reaches a stop before the Orchard Lane stop line (%s)" % parked)
	var warning_at := -1.0
	var arrival_at := -1.0
	var occupied_by_coach := false
	var stayed_closed := true
	var opened := false
	for frame in PASS_FRAMES:
		await physics_frame
		if warning_at < 0.0 and signals.phase == Crossings.Phase.WARNING:
			warning_at = signals.clock
			_check(signals.lamps[0].emission_energy_multiplier != signals.lamps[1].emission_energy_multiplier and road.crossings._bell.playing, "Orchard Lane flashes its warning lights and sounds its bell")
			await _verify_pause("warning")
		if _occupies_road(locomotive) and arrival_at < 0.0:
			arrival_at = signals.clock
			await _verify_pause("locomotive in the crossing")
		var coach_on_road := _occupies_road(coach)
		occupied_by_coach = occupied_by_coach or coach_on_road
		if _occupies_road(locomotive) or coach_on_road:
			stayed_closed = stayed_closed and signals.phase == Crossings.Phase.CLOSED and signals.arm_fraction == 1.0 and signals.lamps[0].emission_energy_multiplier != signals.lamps[1].emission_energy_multiplier
		if occupied_by_coach and signals.phase == Crossings.Phase.OPEN:
			opened = signals.arm_fraction == 0.0 and _bounds(coach).end.z < -Crossings.ROAD_HALF_WIDTH
			break
	_check(warning_at >= 0.0 and arrival_at - warning_at >= 5.0, "Warning starts %.2f seconds before the locomotive occupies the road" % (arrival_at - warning_at))
	_check(occupied_by_coach and stayed_closed and opened, "Arms stay down and lights flash through both cars, then the crossing reopens")
	_check(contacts.is_empty() and impacts.is_empty() and game.car.damage == 0.0 and not game.hud._best.visible, "A car waiting behind the stop line has no contact or damage")
	_key(KEY_W, true)
	for frame in 480:
		await physics_frame
		if crossing.to_local(game.car.global_position).x > 14.0:
			break
	_key(KEY_W, false)
	_check(crossing.to_local(game.car.global_position).x > 14.0 and game.car.grounded and game.car.damage == 0.0, "The road is drivable once the crossing reopens")


func _verify_pause(label: String) -> void:
	_key(KEY_P, true)
	_key(KEY_P, false)
	var paused := _rail_state()
	await _frames(40)
	_check(not game.running and game.car.freeze and _rail_state() == paused and road.crossings._bell.stream_paused, "Pause holds rail traffic and its bell, lamps and arms during " + label)
	_tap(game.hud._resume_button)
	await _frames(2)
	_check(game.running and road.crossings.clock > paused[0] and not road.crossings._bell.stream_paused, "Touch Resume continues the crossing during " + label)


func _hit_train(body: AnimatableBody3D) -> void:
	var position := Vector3(0.0, Crossings.DECK_TOP + 0.68, 0.0)
	var approach := Vector3.ZERO
	if body == coach:
		position = Vector3(-7.0, Crossings.ROAD_TOP + 0.68, 0.0)
		approach = crossing.global_basis.x * 14.0
	game.car.reset_to(Transform3D(Basis.looking_at(crossing.global_basis.x), crossing.to_global(position)))
	if body == coach:
		for frame in PASS_FRAMES:
			await physics_frame
			if _bounds(locomotive).end.z < 0.0:
				break
	game.car.linear_velocity = approach
	var start := game.car.global_position
	var train_start := body.global_position
	for frame in PASS_FRAMES:
		await physics_frame
		if contacts.has(body):
			await _frames(3)
			break
	var motion := (game.car.linear_velocity - approach).slide(Vector3.UP).length()
	var name := String(body.get_parent().name)
	var contact_names := contacts.map(func(contact: PhysicsBody3D) -> StringName: return contact.get_parent().name)
	var closing_speed: float = impacts.get(body, 0.0)
	_check(_occupies_road(body) and body.global_position.distance_to(train_start) > 0.1 and contacts == [body] and closing_speed > 0.0, "%s makes the independent moving-body contact at %.2f m/s (%s)" % [name, closing_speed, contact_names])
	_check(motion > 3.0 and game.car.global_position.distance_to(start) > 0.1, name + " changes road-car velocity by %.2f m/s" % motion)
	_check(game.car.damage > 0.0 and game.hud._best.visible and game.hud._best.text == AppLocale.t("DAMAGE   %d%%" % clampi(roundi(game.car.damage * 100.0), 1, 99)), name + " updates road damage and its HUD (%.2f%%)" % (game.car.damage * 100.0))


func _verify_vertical_separation() -> void:
	var deck := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(10.0, 0.4, 6.0)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	deck.add_child(collider)
	crossing.add_child(deck)
	deck.position.y = 6.0
	deck.add_to_group(&"driving_terrain")
	var position := Vector3(0.0, 6.88, 0.0)
	game.car.reset_to(Transform3D(Basis.looking_at(crossing.global_basis.x), crossing.to_global(position)))
	var both_passed_under := [false, false]
	for frame in PASS_FRAMES:
		await physics_frame
		for index in 2:
			var bounds := _bounds([locomotive, coach][index])
			if bounds.has_point(Vector3(position.x, bounds.get_center().y, position.z)):
				both_passed_under[index] = true
		if both_passed_under.all(func(passed: bool) -> bool: return passed) and _bounds(coach).end.z < -Crossings.ROAD_HALF_WIDTH:
			break
	_check(both_passed_under == [true, true] and game.car.grounded and crossing.to_local(game.car.global_position).y > 6.5, "Both train cars pass below the road car with their footprints overlapping")
	_check(contacts.is_empty() and impacts.is_empty() and game.car.damage == 0.0, "Vertical separation prevents contact and damage")
	deck.queue_free()


func _verify_garage_railway() -> void:
	_key(KEY_P, true)
	_key(KEY_P, false)
	_tap(game.hud._pause_garage)
	await process_frame
	_tap(game.hud._railway_button)
	for index in 3:
		_tap(game.hud._rail_route_button)
	_tap(game.hud._rail_launch_button)
	await process_frame
	var railway := game.railway
	_check(railway != null and railway.shuttle_id == "surface", "Returning to Garage allows launching the original Surface Shuttle")
	if railway != null:
		var start: Vector3 = railway.stock.locomotive.global_position
		for index in 4:
			_key(KEY_W, true)
			_key(KEY_W, false)
		await _frames(72)
		_check(railway.stock.locomotive.global_position.distance_to(start) > 0.5 and railway.hud.is_visible_in_tree(), "The Garage Railway responds to throttle and keeps its service HUD")


func _bounds(body: AnimatableBody3D) -> AABB:
	var collider := body.get_child(0) as CollisionShape3D
	var size: Vector3 = collider.shape.size
	return crossing.global_transform.affine_inverse() * collider.global_transform * AABB(-size * 0.5, size)


func _occupies_road(body: AnimatableBody3D) -> bool:
	var bounds := _bounds(body)
	return bounds.position.z < Crossings.ROAD_HALF_WIDTH and bounds.end.z > -Crossings.ROAD_HALF_WIDTH


func _rail_state() -> Array:
	return [
		road.crossings.clock, signals.phase, signals.arm_fraction, signals.clock,
		signals.lamps[0].emission_energy_multiplier, signals.lamps[1].emission_energy_multiplier,
		signals.arms[0].rotation.z, signals.arms[1].rotation.z,
		locomotive.global_transform, coach.global_transform, road.stock._wheels[0].rotation.x,
	]


func _restart() -> void:
	_key(KEY_R, true)
	_key(KEY_R, false)
	contacts.clear()
	impacts.clear()
	await _frames(4)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(button: Button) -> void:
	var event := InputEventScreenTouch.new()
	event.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _check(condition: bool, detail: String) -> void:
	checks += 1
	if condition:
		print("PASS ", detail)
	else:
		failures += 1
		push_error(detail)
