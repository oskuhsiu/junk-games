extends SceneTree

const Town = preload("res://scripts/port_alder.gd")
const Building = preload("res://scripts/breakable_building.gd")
const Layout = preload("res://scripts/port_alder_layout.gd")
const PROPS := {
	"cone": [Vector2(-5.2, -11), 4400.0],
	"sign": [Vector2(3, 53), 6600.0],
	"tire": [Vector2(80, -129), 8800.0],
	"crate": [Vector2(-4.23, 286.875), 13200.0],
	"drum": [Vector2(83, 4.8), 16500.0]
}
const FARM := Vector2(-279, 33)
const NEIGHBOR := Vector2(-247, 33)
const FARM_HEADING := -PI * 0.5

var game: RacingGame
var target: PhysicsBody3D
var hits: Array[float] = []
var contact_normal := Vector3.ZERO
var incoming := 0.0
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = "user://crashable-smoke-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await _frames(2)
	game.hud.free_drive_requested.emit()
	await _frames(40)
	_check(game.running and game.free_drive and game.vehicle_index == 0, "Garage enters Free Drive with Rally Pickup")
	_watch_car()
	for test in [_props, _sedan, _mixer]:
		if await test.call() != true:
			_check(false, "Scenario did not complete: " + test.get_method())
	Input.action_release("accelerate")
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Crashable Free Drive: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _props() -> bool:
	for kind: String in PROPS:
		var threshold: float = PROPS[kind][1]
		var threshold_speed := threshold / game.car.mass
		for margin: float in [-0.5, 0.5]:
			await _restart()
			var prop := _prop(kind)
			var yaw := prop.rotation.y
			var start := prop.global_position
			var pace := threshold_speed + margin
			await _drive_into(prop, yaw, pace, 9.0 + pace * pace * 0.095)
			var should_break := margin > 0
			var strength := hits[0] if hits else 0.0
			_check(strength > 0 and (strength >= threshold) == should_break and prop.broken == should_break,
				"%s threshold %.0f at %.2f m/s, measured %.0f" % [kind, threshold, incoming, strength])
			Input.action_press("accelerate")
			await _frames(55)
			Input.action_release("accelerate")
			if should_break:
				_check(prop.wreck_mesh != null and prop.collider.shape != prop.intact_shape and prop.wreck_mesh.transform.is_equal_approx(prop.collider.transform), "Wreck mesh and replacement collider share the " + kind + " pose")
				_check((game.car.global_position - start).dot(-Basis(Vector3.UP, yaw).z) > 2.0, "Car passes broken " + kind)
				game.hud.pause_requested.emit()
				await _frames(8)
				game.hud.start_requested.emit()
				await _frames(3)
				_check(prop.broken, "Pause and resume preserve broken " + kind)
			else:
				_check(prop.global_position.distance_to(start) > 0.65, "Subthreshold contact physically moves " + kind)
			await _restart()
			_check(not prop.broken and prop.wreck_mesh == null and prop.collider.shape == prop.intact_shape and prop.global_position.distance_to(start) < 0.12, "Restart restores " + kind)
	for kind: String in PROPS:
		await _wreckage_after_drive(kind, PROPS[kind][1] / game.car.mass + 2.0)
	await _wreckage_after_drive("tire", PROPS["tire"][1] / game.car.mass + 0.5)
	for kind in ["sign", "crate"]:
		await _restart()
		var prop := _prop(kind)
		var start := prop.global_transform
		if kind == "sign":
			await _drive_into(prop, prop.rotation.y - 0.45, 4.8, 12.0, 0.85)
		else:
			await _drive_into(prop, prop.rotation.y, 2.8, 10.0)
		await _frames(120)
		_check(not prop.broken and prop.position.distance_to(start.origin) > 0.7, "A gentle tap moves the intact " + kind)
		if kind == "sign":
			_check(prop.global_basis.y.dot(Vector3.UP) < 0.2, "Low-speed impact tips the intact folding sign")
	for method in ["edge", "garage"]:
		await _restart()
		var sign := _prop("sign")
		var start := sign.global_position
		var crate := _prop("crate")
		var crate_start := crate.global_position
		await _drive_into(sign, sign.rotation.y, 8.0, 16.0)
		_check(sign.broken and absf(incoming - 8.0) < 0.4, "8 m/s breaks the folding sign before " + method)
		await _drive_into(crate, crate.rotation.y, 13.0, 26.0)
		_check(crate.broken, "Crate breaks before " + method)
		if method == "edge":
			await _place(Vector3(1000, -10, 1000), 0.0)
		else:
			game.hud.pause_requested.emit()
			game.hud.selection_requested.emit()
			game.hud.events_requested.emit()
			game.hud.free_drive_requested.emit()
			_watch_car()
		await _frames(40)
		sign = _prop("sign")
		crate = _prop("crate")
		_check(not crate.broken and crate.collider.shape == crate.intact_shape and crate.global_position.distance_to(crate_start) < 0.12, method + " restores the crate")
		_check(game.running and not sign.broken and sign.collider.shape == sign.intact_shape and sign.global_position.distance_to(start) < 0.12, method + " restores the sign")
	await _drive_into(_prop("crate"), _prop("crate").rotation.y, 8.0, 16.0)
	_check(not _prop("crate").broken and hits.size() > 0 and absf(incoming - 8.0) < 0.4, "Same 8 m/s approach leaves crate intact")
	return true


func _wreckage_after_drive(kind: String, pace: float) -> void:
	await _restart()
	var prop := _prop(kind)
	await _drive_into(prop, prop.rotation.y, pace, 10.0 + pace * pace * 0.093)
	Input.action_press("accelerate")
	await _frames(24)
	Input.action_release("accelerate")
	Input.action_press("brake")
	await _frames(90)
	Input.action_release("brake")
	var before_reverse := game.car.global_position
	var backward := game.car.global_basis.z
	Input.action_press("reverse")
	await _frames(160)
	Input.action_release("reverse")
	await _frames(90)
	_check(hits.size() > 0 and prop.broken and game.car.reverse_gear and (game.car.global_position - before_reverse).dot(backward) > 0.5, "%s breaks under %.1f m/s approach and driver reverses away" % [kind, pace])
	var pieces: Array[RigidBody3D] = [prop]
	pieces.append_array(prop._debris)
	_check(pieces.size() == prop.pieces.size(), "All %s wreck pieces still exist" % kind)
	var space := game.get_world_3d().direct_space_state
	for index in pieces.size():
		var piece := pieces[index]
		var meshes := piece.find_children("*", "MeshInstance3D", false, false)
		var hulls := piece.find_children("*", "CollisionShape3D", false, false)
		if meshes.is_empty() or hulls.is_empty():
			_check(false, "%s wreck %d is missing its mesh or hull" % [kind, index])
			continue
		var art := meshes[0] as MeshInstance3D
		var hull := hulls[0] as CollisionShape3D
		var visual_center := art.to_global(art.get_aabb().get_center())
		var geometry := hull.shape.get_debug_mesh()
		var hull_center := hull.to_global(geometry.get_aabb().get_center())
		var query := PhysicsPointQueryParameters3D.new()
		query.position = hull_center
		var active := false
		for hit in space.intersect_point(query):
			if hit.collider == piece:
				active = true
				break
		var lowest := Vector3(0, INF, 0)
		for vertex in geometry.get_faces():
			var world := hull.to_global(vertex)
			if world.y < lowest.y:
				lowest = world
		var support := PhysicsRayQueryParameters3D.create(lowest + Vector3.UP * 0.14, lowest + Vector3.DOWN * 0.26)
		support.exclude = [piece.get_rid()]
		support.hit_from_inside = true
		var grounded := not space.intersect_ray(support).is_empty() and absf(piece.linear_velocity.y) < 1.5
		var above_road := minf(visual_center.y, hull_center.y) > -0.12 and maxf(visual_center.y, hull_center.y) < 1.5
		_check(grounded and above_road and active and art.is_visible_in_tree() and not hull.disabled,
			"%s wreck %d after reversing: mesh y %.3f, hull y %.3f, ground support %s" % [kind, index, visual_center.y, hull_center.y, grounded])


func _sedan() -> bool:
	await _select("family_sedan")
	var crate := _prop("crate")
	await _drive_into(crate, crate.rotation.y, 4.0, 12.0)
	_check(hits.size() > 0 and hits[0] < 13200 and absf(incoming - 4.0) < 0.4 and not crate.broken and game.car.damage == 0.0, "Sedan nudges the crate and retains full power")
	var healthy := await _acceleration_sample()
	_check(game.audio._engine.playing, "Healthy sedan engine runs under throttle")
	var original_scale := game.car._damage_body.scale
	var house := _house(FARM) as Building
	await _drive_into(house, FARM_HEADING, 18.0, 94.0)
	var first_damage := game.car.damage
	_check(hits.size() == 1 and absf(incoming - 18.0) < 0.45 and contact_normal.x < -0.99 and hits[0] < 65000 and house.damage_stage == 1, "Sedan cracks the farmhouse head-on at 18 m/s")
	_check(first_damage > 0.0 and first_damage < 1.0 and game.car._damage_body.scale.z < original_scale.z and game.car._engine_smoke.emitting and game.hud._best.text.begins_with("DAMAGE"), "Sedan takes driveable damage on a fixed building")
	Input.action_press("accelerate")
	await _frames(135)
	game.hud.pause_requested.emit()
	await _frames(30)
	game.hud.start_requested.emit()
	await _frames(90)
	Input.action_release("accelerate")
	_check(hits.size() < 8 and hits.filter(func(s: float) -> bool: return s >= 5.0 * game.car.mass).size() == 1 and is_equal_approx(game.car.damage, first_damage) and house.damage_stage < 3, "Uninterrupted wall pressure through pause counts once")
	_check(game.car.global_position.x < -283.5, "Intact farmhouse blocks passage")
	var damaged := await _acceleration_sample()
	print("Sedan damage %.1f%%: first-second acceleration %.2f to %.2f m/s" % [first_damage * 100.0, healthy, damaged])
	_check(damaged > 0.2 and damaged < healthy * 0.96, "Sedan acceleration drops from %.2f to %.2f m/s in one second" % [healthy, damaged])
	await _disable_sedan(house)
	var stalled := await _acceleration_sample()
	Input.action_press("reverse")
	await _frames(60)
	Input.action_release("reverse")
	_check(not game.audio._engine.playing and game.hud._best.text == "ENGINE DISABLED", "Disabled engine stays silent under sustained throttle")
	_check(stalled < 0.12 and game.car.speed_kph < 0.4, "Disabled sedan cannot drive forward or reverse")
	await _restart()
	_check(game.car.damage == 0.0 and game.car._damage_body.scale.is_equal_approx(original_scale) and absf(await _acceleration_sample() - healthy) < 0.25, "Restart restores sedan propulsion")
	await _disable_sedan(house)
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	game.hud.start_requested.emit()
	await _frames(35)
	_check(game.free_drive and game.car.damage == 0.0 and game.car._damage_body.scale.is_equal_approx(original_scale) and absf(await _acceleration_sample() - healthy) < 0.25, "Town Garage restores a disabled sedan")
	await _disable_sedan(house)
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	game.hud.events_requested.emit()
	game.hud.start_requested.emit()
	await _frames(35)
	_check(not game.free_drive and game.running and game.car.damage == 0.0 and game.car._damage_body.scale.is_equal_approx(original_scale), "Time Trial starts with a healthy sedan")
	return true


func _disable_sedan(house: PhysicsBody3D) -> void:
	for attempt in 6:
		if game.car.damage >= 1.0:
			break
		await _drive_into(house, FARM_HEADING, 25.0, 95.0)
	_check(game.car.damage == 1.0 and game.hud._best.text == "ENGINE DISABLED", "Separated hard collisions disable the sedan")


func _mixer() -> bool:
	await _select("concrete_mixer")
	var crate := _prop("crate")
	await _drive_into(crate, crate.rotation.y, 4.0, 12.0)
	_check(hits.size() > 0 and absf(incoming - 4.0) < 0.4 and hits[0] >= 13200 and crate.broken, "Mixer breaks the same crate at 4 m/s")
	_check(await _acceleration_sample() > 2.0 and game.car.damage == 0.0, "Mixer drives after breaking a light object")
	await _wreckage_after_drive("crate", 14.0)
	await _restart()
	var house := _house(FARM) as Building
	var neighbor := _house(NEIGHBOR)
	await _drive_into(house, FARM_HEADING, 6.0, 22.0)
	_check(hits.size() > 0 and hits[0] < 65000 and house.damage_stage < 3, "Mixer nudges the farmhouse below threshold")
	for method in ["restart", "edge", "garage"]:
		await _drive_into(house, FARM_HEADING, 18.0, 104.0)
		_check(hits.size() > 0 and absf(incoming - 18.0) < 0.45 and contact_normal.x < -0.99 and hits[0] >= 65000 and house.damage_stage == 3, "Mixer collapses the same farmhouse head-on at 18 m/s")
		target = neighbor
		hits.clear()
		Input.action_press("accelerate")
		await _frames(280)
		Input.action_release("accelerate")
		_check(game.car.global_position.x > -274.5 and game.car.global_position.x < -251.5 and hits.size() > 0, "Mixer clears the ruin and hits its intact neighbor")
		_check(game.car.damage > 0.0, "Heavy fixed impact damages mixer")
		game.hud.pause_requested.emit()
		await _frames(10)
		game.hud.start_requested.emit()
		await _frames(5)
		_check(house.damage_stage == 3 and house.damage_art.is_visible_in_tree() and not house._ruin_hulls.is_empty() and house.get_child(0).disabled, "Pause keeps farmhouse rubble")
		match method:
			"restart":
				await _restart()
			"edge":
				await _place(Vector3(1000, -10, 1000), 0.0)
				await _frames(45)
			"garage":
				game.hud.pause_requested.emit()
				game.hud.selection_requested.emit()
				game.hud.events_requested.emit()
				game.hud.free_drive_requested.emit()
				await _frames(40)
				_watch_car()
				house = _house(FARM) as Building
				neighbor = _house(NEIGHBOR)
		_check(game.car.global_position.distance_to(Layout.SPAWN) < 3.0 and house.damage_stage == 0 and game.car.damage == 0.0, "%s restores the house and car at spawn" % method)
		await _drive_into(house, FARM_HEADING, 3.0, 12.0)
		_check(hits.size() > 0 and house.damage_stage < 3 and game.car.global_position.x < -283.5, "%s restores solid farmhouse walls" % method)
	return true


func _drive_into(body: PhysicsBody3D, yaw: float, pace: float, runup: float, lateral: float = 0.0) -> void:
	var center := body.global_position
	var back := Basis(Vector3.UP, yaw).z
	await _place(Vector3(center.x, 0.76, center.z) + back * runup + Basis(Vector3.UP, yaw).x * lateral, yaw)
	target = body
	hits.clear()
	contact_normal = Vector3.ZERO
	for frame in 900:
		if game.car.speed_kph / 3.6 < pace:
			Input.action_press("accelerate")
		else:
			Input.action_release("accelerate")
		incoming = game.car.linear_velocity.dot(-back)
		await physics_frame
		if not hits.is_empty():
			break
	Input.action_release("accelerate")
	print("%s -> %s: approach %.2f, mass %.0f, hits %s" % [RacingGame.VEHICLE_NAMES[game.vehicle_index], body.name, incoming, game.car.mass, hits])


func _watch_car() -> void:
	if not game.car.is_connected("free_drive_impact", _hit):
		game.car.connect("free_drive_impact", _hit)


func _hit(body: PhysicsBody3D, strength: float, normal: Vector3) -> void:
	if body == target:
		hits.append(strength)
		contact_normal = normal


func _prop(kind: String) -> Town.RoadProp:
	var point: Vector2 = PROPS[kind][0]
	for i in game.track._prop_starts.size():
		var p: Vector3 = game.track._prop_starts[i].origin
		if Vector2(p.x, p.z).distance_to(point) < 0.05:
			return game.track.road_props[i]
	return null


func _house(point: Vector2) -> PhysicsBody3D:
	for house: PhysicsBody3D in get_nodes_in_group("port_alder_buildings"):
		if Vector2(house.position.x, house.position.z).distance_to(point) < 0.05:
			return house
	return null


func _place(point: Vector3, yaw: float) -> void:
	Input.action_release("accelerate")
	game.car.global_transform = Transform3D(Basis(Vector3.UP, yaw), point)
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.sleeping = false
	game.car.reset_physics_interpolation()
	await _frames(35)


func _acceleration_sample() -> float:
	await _place(Vector3(0, 0.76, 265), 0.0)
	Input.action_press("accelerate")
	await _frames(60)
	Input.action_release("accelerate")
	return game.car.speed_kph / 3.6


func _restart() -> void:
	game.hud.restart_requested.emit()
	await _frames(40)


func _select(id: String) -> void:
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	for attempt in RacingGame.VEHICLE_IDS.size():
		if RacingGame.VEHICLE_IDS[game.vehicle_index] == id:
			break
		game.hud.vehicle_requested.emit()
		await process_frame
	game.hud.free_drive_requested.emit()
	await _frames(40)
	_watch_car()
	_check(game.free_drive and game.running and RacingGame.VEHICLE_IDS[game.vehicle_index] == id, "Garage enters Free Drive with " + id)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
