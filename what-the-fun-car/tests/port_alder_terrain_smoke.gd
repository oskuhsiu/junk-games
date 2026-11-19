extends SceneTree

const Layout = preload("res://scripts/port_alder_layout.gd")
const Driver = preload("res://tools/circuit_driver.gd")

var game: RacingGame
var failures := 0
var pictures := ""
var selection := "all"
var route := ""
var stages: Dictionary[String, Vector3] = {}
var surfaces: Dictionary[MeshInstance3D, TriangleMesh] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--route="):
			selection = arg.trim_prefix("--route=")
		elif arg.begins_with("--pictures="):
			pictures = arg.trim_prefix("--pictures=")
	if not pictures.is_empty():
		if not _check(DisplayServer.get_name() != "headless" and DirAccess.make_dir_recursive_absolute(pictures) == OK, "picture output is writable with rendering enabled"):
			quit(1)
			return
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = "user://port-alder-terrain-smoke-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await _frames(2)
	var cases := {"orchard": _orchard, "airfield": _airfield, "gully": _gully, "hairpin": _hairpin, "gravel": _gravel}
	_check(selection == "all" or cases.has(selection), "requested route exists")
	for name: String in cases:
		if selection == "all" or selection == name:
			route = name
			var before := failures
			var completed: Variant = await cases[name].call()
			_check(completed == true, "finished driving the route")
			print("RESULT %s %s" % [route, "PASS" if failures == before else "FAIL"])
	Driver.release()
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("Port Alder terrain: %d failures" % failures)
	quit(int(failures > 0))


func _garage(vehicle: String) -> bool:
	Driver.release()
	if game.running:
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
	var selected := RacingGame.VEHICLE_IDS.find(vehicle)
	for index in posmod(selected - game.vehicle_index, RacingGame.VEHICLE_IDS.size()):
		game.hud.vehicle_requested.emit()
		await process_frame
	if game.free_drive:
		game.hud.start_requested.emit()
	else:
		game.hud.free_drive_requested.emit()
	await _frames(55)
	surfaces.clear()
	for child in game.track.get_children():
		var mesh := child as MeshInstance3D
		if mesh != null and mesh.visible and mesh.mesh != null:
			surfaces[mesh] = mesh.mesh.generate_triangle_mesh()
	return _check(game.free_drive and game.running and game.car.vehicle_index == selected and game.car.grounded, "Garage starts " + vehicle)


func _drive(target: Vector2, speed := 7.0, tolerance := 2.2) -> bool:
	var start := game.car.global_position
	var previous := start
	var initial_distance := _point().distance_to(target)
	var limit := ceili((initial_distance / speed * 3.0 + 12.0) * Engine.physics_ticks_per_second)
	var airborne := 0
	var max_airborne := 0
	for frame in limit:
		var offset := target - _point()
		if offset.length() <= tolerance:
			return _check(max_airborne <= 45, "wheel support through %s (longest airborne interval %d ticks)" % [target, max_airborne])
		var basis := game.car.global_basis
		var heading := Vector2(-basis.z.x, -basis.z.z).angle_to(offset)
		var steering := clampf(heading * 2.5, -1.0, 1.0)
		var pace := lerpf(speed, minf(speed, 3.5), smoothstep(0.15, 0.9, absf(heading)))
		var actual := game.car.linear_velocity.dot(-game.car.global_basis.z)
		Input.action_press("steer_right", maxf(0.0, steering))
		Input.action_press("steer_left", maxf(0.0, -steering))
		Input.action_press("accelerate", clampf((pace - actual) * 0.85, 0.0, 1.0))
		Input.action_press("brake", clampf((actual - pace) * 0.4, 0.0, 0.85))
		await physics_frame
		var current := game.car.global_position
		if current.distance_to(previous) > 3.0 or not game.running:
			return _check(false, "drive interrupted between %s and %s at %s" % [previous, target, current])
		airborne = 0 if game.car.grounded else airborne + 1
		max_airborne = maxi(max_airborne, airborne)
		previous = current
	return _check(false, "unable to reach %s from %s, ended at %s, speed %.2f km/h, damage %.2f" % [target, start, game.car.global_position, game.car.speed_kph, game.car.damage])


func _follow(points: Array, speed := 7.0) -> bool:
	for point: Vector2 in points:
		if not await _drive(point, speed):
			return false
	return true


func _hold() -> bool:
	Driver.release()
	Input.action_press("brake")
	await _frames(120)
	var parked := game.car.global_position
	var drift := 0.0
	var supported := true
	for frame in 90:
		await physics_frame
		drift = maxf(drift, game.car.global_position.distance_to(parked))
		supported = supported and game.car.grounded
	print("HOLD ", route, " y=", parked.y, " drift_m=", drift, " km/h=", game.car.speed_kph)
	return _check(supported and drift < 0.3 and game.car.speed_kph < 0.8, "parked with continuous ground contact for 1.5 seconds")


func _point() -> Vector2:
	var position := game.car.global_position
	return Vector2(position.x, position.z)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _stage(label: String) -> bool:
	var position := game.car.global_position
	stages[label] = position
	var ray := PhysicsRayQueryParameters3D.create(position + Vector3.UP, position + Vector3.DOWN * 3)
	ray.exclude = [game.car.get_rid()]
	var hit := game.car.get_world_3d().direct_space_state.intersect_ray(ray)
	if not _check(not hit.is_empty(), label + " has a physical surface under the vehicle"):
		return false
	var wheel_gaps := PackedFloat32Array()
	for wheel in game.car._wheels:
		var nearest := PhysicsRayQueryParameters3D.create(wheel.global_position + Vector3.UP, wheel.global_position + Vector3.DOWN * 4)
		nearest.exclude = [game.car.get_rid()]
		var ground := game.car.get_world_3d().direct_space_state.intersect_ray(nearest)
		if not _check(not ground.is_empty(), label + " has ground beneath " + str(wheel.name)):
			continue
		var parts := wheel.find_children("*", "MeshInstance3D", true, false)
		if wheel is MeshInstance3D:
			parts.push_front(wheel)
		var clearance := INF
		var contact: Vector3 = ground.position
		var normal: Vector3 = ground.normal
		for part: MeshInstance3D in parts:
			for vertex in part.mesh.get_faces():
				clearance = minf(clearance, (part.to_global(vertex) - contact).dot(normal))
		wheel_gaps.append(clearance)
		if game.car.speed_kph < 0.8 or label == "shoulder":
			_check(absf(clearance) <= 0.24, "%s %s tire clearance %.3f m" % [label, wheel.name, clearance])
	_check(game.hud._map.car_position.distance_to(_point()) < 2.0, label + " places the vehicle on the minimap")
	var painted := -INF
	for mesh: MeshInstance3D in surfaces:
		var start := mesh.to_local(position + Vector3.UP)
		var end := mesh.to_local(position + Vector3.DOWN * 5)
		if mesh.get_aabb().intersects_segment(start, end) == null:
			continue
		var face := surfaces[mesh].intersect_segment(start, end)
		if not face.is_empty():
			painted = maxf(painted, mesh.to_global(face.position).y)
	_check(absf(painted - float(hit.position.y)) < 0.20, "%s visible land %.3f aligns with support %.3f" % [label, painted, float(hit.position.y)])
	print("STAGE %s %s | body %s | support %s | visible_y %.3f | tire_gaps %s | camera %s | tick %d" % [route, label, position, hit.position, painted, wheel_gaps, game.camera.global_position, Engine.get_physics_frames()])
	if not pictures.is_empty():
		RenderingServer.force_draw()
		var capture := root.get_texture().get_image()
		_check(capture.save_png(pictures.path_join("%s-%s.png" % [route, label])) == OK, "saved " + label)
	return true


func _check(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		push_error("%s: %s" % [route, message])
	return ok


func _ground_below(point: Vector3, excluded: PhysicsBody3D) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3, point + Vector3.DOWN * 5)
	ray.exclude = [excluded.get_rid()]
	return game.car.get_world_3d().direct_space_state.intersect_ray(ray)


func _check_orchard_scenery() -> void:
	var buildings := 0
	for house: StaticBody3D in get_nodes_in_group("port_alder_buildings"):
		var center := house.global_position
		if center.x < -300 or center.x > -66 or absf(center.z) > 75:
			continue
		buildings += 1
		var footprint: Vector3 = house.get_meta("footprint_size")
		for x in [-0.47, 0.47]:
			for z in [-0.47, 0.47]:
				var corner := house.to_global(Vector3(footprint.x * x, 0.0, footprint.z * z))
				var hit := _ground_below(corner, house)
				_check(not hit.is_empty() and absf(corner.y - hit.position.y) < 0.25, "%s foundation fits ground at %s" % [house.name, corner])
	var trees := 0
	for trunk: StaticBody3D in get_nodes_in_group("port_alder_tree_trunks"):
		trees += 1
		var hit := _ground_below(trunk.global_position, trunk)
		_check(not hit.is_empty() and absf(trunk.global_position.y - hit.position.y) < 0.15, str(trunk.name) + " meets the orchard ground")
	var props := 0
	for prop: RigidBody3D in game.track.road_props:
		var point := prop.global_position
		if point.x < -265 or point.x > -86 or absf(point.z) > 17:
			continue
		props += 1
		var hit := _ground_below(point, prop)
		if not _check(not hit.is_empty(), str(prop.name) + " has physical ground beneath it"):
			continue
		var shape: CollisionShape3D = prop.get("collider")
		var outline := shape.shape.get_debug_mesh()
		var clearance := INF
		for surface in outline.get_surface_count():
			var vertices: PackedVector3Array = outline.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				clearance = minf(clearance, (shape.to_global(vertex) - hit.position).dot(hit.normal))
		_check(absf(clearance) < 0.22, "%s prop base clearance %.3f m" % [prop.name, clearance])
	_check(buildings > 5 and trees > 10 and props > 5, "sampled roadside foundations, tree bases and movable objects")
	print("SCENERY buildings=%d trees=%d props=%d" % [buildings, trees, props])


func _orchard() -> bool:
	if not await _garage("family_sedan"):
		return false
	_check_orchard_scenery()
	if not await _follow([Vector2(0, 1), Vector2(-65, 0)]) or not _stage("market-foot"):
		return false
	if not await _drive(Vector2(-120, 0)) or not await _hold() or not _stage("slope-stop"):
		return false
	if not await _drive(Vector2(-150, 12), 4.0) or not _stage("shoulder"):
		return false
	if not await _drive(Vector2(-180, 0), 5.0) or not _stage("summit"):
		return false
	if not await _drive(Vector2(-277, 0)) or not _stage("orchard-foot"):
		return false
	_check(stages.summit.y > maxf(stages["market-foot"].y, stages["orchard-foot"].y) + 6.0, "sedan gains and loses elevation across the orchard")
	if not await _follow([Vector2(-303, 0), Vector2(-309, -7), Vector2(-304, -14), Vector2(-297, -8), Vector2(-291, 0)], 4.0):
		return false
	if not await _follow([Vector2(-180, 0), Vector2(-65, 0), Vector2(0, 0)]) or not _stage("market-return"):
		return false
	game.hud.pause_requested.emit()
	game.hud.restart_requested.emit()
	await _frames(60)
	if not _check(_point().distance_to(Vector2(Layout.SPAWN.x, Layout.SPAWN.z)) < 2.0 and game.running, "Restart returns to the road spawn"):
		return false
	return await _follow([Vector2(0, 1), Vector2(-65, 0), Vector2(-180, 0), Vector2(-277, 0)])


func _airfield() -> bool:
	if not await _garage("airfield_plane"):
		return false
	var spawn := Layout.AIRFIELD_SPAWN
	if not _check(_point().distance_to(Vector2(spawn.x, spawn.z)) < 1.0, "aircraft starts on runway"):
		return false
	if not await _follow([Vector2(-12, -339), Vector2(0, -336), Vector2(0, -310), Vector2(0, -265), Vector2(0, -236)], 5.5):
		return false
	return _stage("taxi-into-town")


func _mapped(points: Array) -> bool:
	var map := game.hud._map
	for point: Vector2 in points:
		var nearest := INF
		for street: Array in map.streets:
			for index in range(1, street.size()):
				var nearest_point := Geometry2D.get_closest_point_to_segment(point, street[index - 1], street[index])
				nearest = minf(nearest, nearest_point.distance_to(point))
		if not _check(map.open_area and nearest < 2.0, "minimap includes road at %s (distance %.1f m)" % [point, nearest]):
			return false
	return true


func _gully() -> bool:
	if not await _garage("rally_pickup_v1"):
		return false
	var north := Vector2(352, -108)
	var bottom := Vector2(375, -140)
	var east := Vector2(420, -141)
	var descent := [Vector2(352, -119), Vector2(355, -127), Vector2(361, -134), Vector2(368, -138)]
	_mapped([north, descent[1], bottom, Vector2(401, -141), east])
	if not await _follow([Vector2(0, -87), Vector2(153, -87), Vector2(240, -108), north], 5.0) or not _stage("north-bank"):
		return false
	for index in descent.size():
		if not await _drive(descent[index], 4.5):
			return false
		if index == 1 and not _stage("descending"):
			return false
	if not await _drive(bottom, 4.0) or not _stage("floor"):
		return false
	if not await _hold() or not await _follow([Vector2(382, -139), Vector2(390, -142), Vector2(405, -141), east], 4.0) or not _stage("east-bank"):
		return false
	_check(stages.floor.y < -1.0 and minf(stages["north-bank"].y, stages["east-bank"].y) > stages.floor.y + 2.0, "pickup descends below both banks")
	if not await _follow([Vector2(420, -157), Vector2(415, -163), Vector2(409, -158), Vector2(414, -150), east], 3.5):
		return false
	if not await _follow([Vector2(406, -141), bottom], 4.0) or not _stage("reverse-floor") or not await _hold():
		return false
	descent.reverse()
	if not await _follow(descent, 4.0) or not await _drive(north, 4.0) or not _stage("reverse-north-bank"):
		return false
	var bypass_height := INF
	for point: Vector2 in [Vector2(370, -108), Vector2(397, -108), Vector2(420, -108), Vector2(420, -125), east]:
		if not await _drive(point, 5.0):
			return false
		bypass_height = minf(bypass_height, game.car.global_position.y)
	print("BYPASS minimum sampled body height ", bypass_height)
	return _check(bypass_height > stages.floor.y + 2.0, "original bypass stays above gully floor") and _stage("bypass-return")


func _hairpin() -> bool:
	return await _ridge("family_sedan", false)


func _gravel() -> bool:
	return await _ridge("rally_pickup_v1", true)


func _ridge(vehicle: String, gravel: bool) -> bool:
	var paved := [Vector2(-70, 336), Vector2(-90, 342), Vector2(-108, 348), Vector2(-119, 352), Vector2(-126, 358), Vector2(-128, 365), Vector2(-126, 372), Vector2(-119, 377), Vector2(-107, 379), Vector2(-90, 381), Vector2(-72, 384), Vector2(-55, 389)]
	var shortcut := [Vector2(-61, 341), Vector2(-61, 352), Vector2(-61, 365), Vector2(-61, 375), Vector2(-59, 383), Vector2(-53, 389)]
	var branch := Vector2(-60, 333)
	var lookout := Vector2(-46, 391)
	if not await _garage(vehicle):
		return false
	_mapped([branch, paved[5], paved[8], shortcut[3], lookout])
	if not await _follow([Vector2(0, 1), Vector2(76, 0), Vector2(76, 160), Vector2(0, 160), Vector2(0, 305), Vector2(-54, 312), Vector2(-54, 320), Vector2(-57, 326), branch], 5.0):
		return false
	if not _stage("fork"):
		return false
	var ascent: Array = shortcut if gravel else paved
	var speed := 5.0 if gravel else 5.5
	var fork_distance := game.distance_driven
	for index in ascent.size():
		if not await _drive(ascent[index], 3.2 if gravel and index == 0 else speed, 1.9):
			return false
		if index == (2 if gravel else 5):
			if not await _hold() or not _stage("mid-climb"):
				return false
	if not await _drive(lookout, speed) or not _stage("lookout"):
		return false
	var gain := stages.lookout.y - stages.fork.y
	var length := game.distance_driven - fork_distance
	print("ASCENT %s distance_m=%.1f gain_m=%.2f average_grade_percent=%.1f" % [route, length, gain, 100.0 * gain / length])
	_check(gain > 12.0 and stages["mid-climb"].y > stages.fork.y + 2.0 and stages["mid-climb"].y < stages.lookout.y - 2.0, "continuous climb through middle elevation to ridge")
	if not await _follow([Vector2(-36, 391), Vector2(-29, 394), Vector2(-28, 401)], 3.3) or not _stage("sea"):
		return false
	if not await _follow([Vector2(-34, 402), Vector2(-40, 398), Vector2(-46, 390)], 3.3) or not _stage("look-back"):
		return false
	paved.reverse()
	if not await _follow(paved, 5.5) or not await _follow([branch, Vector2(-55, 324), Vector2(-54, 312), Vector2(0, 305), Vector2(0, 275)]):
		return false
	return _stage("outer-road-return") and _check(stages["outer-road-return"].y < stages.lookout.y - 12.0, "returns to established lowland road")
