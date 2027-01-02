extends SceneTree

const Layout = preload("res://scripts/port_alder_layout.gd")

var game: RacingGame
var failures := 0
var scenario := "Garage"
var observations: Array[Dictionary] = []
var record_before := ""
var impact := 0.0
var density: Dictionary
var _has_renderer := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _has_renderer:
		print("MultiMesh instance pose checks require a renderer. Headless execution covers physics, density, reset and lifecycle.")
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = "res://build/port-alder-smoke-%d.cfg" % OS.get_process_id()
	var saved := ConfigFile.new()
	saved.set_value("breakwater_bay_v1/rally_pickup_v1/time_trial_1lap_v1", "best_lap_seconds", 84.25)
	assert(saved.save(game.record_path) == OK)
	record_before = FileAccess.get_file_as_string(game.record_path)
	root.add_child(game)
	await _frames(2)
	_check(game.free_drive and not game.running, "Original Garage opens")
	game.hud.free_drive_requested.emit()
	await _frames(45)
	_check(game.free_drive and game.running and game.duty == null, "Garage enters the drivable open town")
	game.car.collision_event.connect(_collision)
	_verify_density()
	_verify_fixed_clearance()
	await _verify_building()
	await _verify_shoulder()
	await _verify_props()
	await _verify_pause_and_recovery()
	await _verify_vehicle_selection()
	scenario = "Garage return"
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	await _frames(2)
	_check(game.free_drive and not game.running and not game.finished, "Pause returns to the Garage")
	_check(game.vehicle_index == 0, "Previous vehicle selection is restored")
	await _verify_metro_only()
	_check(FileAccess.get_file_as_string(game.record_path) == record_before, "Free driving leaves race records byte-for-byte intact")
	var report := FileAccess.open("res://build/port-alder-smoke.json", FileAccess.WRITE)
	assert(report != null)
	report.store_string(JSON.stringify({"failures": failures, "visual_checks": 10 if _has_renderer else 0, "density": density, "observations": observations}, "\t"))
	report.close()
	DirAccess.remove_absolute(game.record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("%s Port Alder: %d physical and lifecycle observations, %d failures" % ["PASS" if failures == 0 else "FAIL", observations.size(), failures])
	quit(0 if failures == 0 else 1)


func _verify_density() -> void:
	scenario = "Loose object coverage"
	var layout_kinds: Dictionary[Vector2i, String] = {}
	for item: Dictionary in Layout.props():
		layout_kinds[Vector2i((item.point * 100.0).round())] = item.kind
	var grid: Dictionary[Vector2i, Array] = {}
	var counts: Dictionary[String, int] = {}
	var districts: Dictionary[String, int] = {}
	var samples: Array[Dictionary] = []
	var live_colliders := 0
	for index in game.track.road_props.size():
		var body: RigidBody3D = game.track.road_props[index]
		var start: Transform3D = game.track._prop_starts[index]
		var design_point := Vector2(start.origin.x, start.origin.z)
		var point := Vector2(body.global_position.x, body.global_position.z)
		var kind := layout_kinds[Vector2i((design_point * 100.0).round())]
		counts[kind] = counts.get(kind, 0) + 1
		var district: String = Layout.district(point)
		districts[district] = districts.get(district, 0) + 1
		var radius := 0.0
		var shapes := 0
		for child in body.get_children():
			if child is CollisionShape3D and not child.disabled:
				shapes += 1
				var bounds: AABB = child.shape.get_debug_mesh().get_aabb()
				for corner in range(8):
					var edge: Vector3 = child.transform * bounds.get_endpoint(corner)
					radius = maxf(radius, Vector2(edge.x, edge.z).length())
		if shapes > 0 and body.collision_layer != 0 and body.collision_mask != 0:
			live_colliders += 1
		var sample := {"point": point, "radius": radius, "kind": kind}
		samples.append(sample)
		var cell := Vector2i((point / 32.0).floor())
		if not grid.has(cell):
			grid[cell] = []
		grid[cell].append(index)
	var roads: Array[Dictionary] = []
	_check(live_colliders == samples.size(), "Every placed object has live native collision", {"objects": samples.size(), "live_colliders": live_colliders})
	var maximum_gap := 0.0
	var minimum_bypass := INF
	for street_index in Layout.STREETS.size():
		var street: Array = Layout.STREETS[street_index]
		var half_width: float = Layout.street_width(street_index) * 0.5
		var projections: Dictionary[int, Dictionary] = {}
		var arc := 0.0
		for segment in range(street.size() - 1):
			var a: Vector2 = street[segment]
			var b: Vector2 = street[segment + 1]
			var forward := (b - a).normalized()
			var right := Vector2(-forward.y, forward.x)
			var bounds := Rect2(a, Vector2.ZERO).expand(b).grow(half_width + 2.0)
			var first := Vector2i((bounds.position / 32.0).floor())
			var last := Vector2i((bounds.end / 32.0).floor())
			for x in range(first.x, last.x + 1):
				for y in range(first.y, last.y + 1):
					for candidate: int in grid.get(Vector2i(x, y), []):
						var sample := samples[candidate]
						var nearest := Geometry2D.get_closest_point_to_segment(sample.point, a, b)
						var distance: float = sample.point.distance_to(nearest)
						if distance > half_width + sample.radius:
							continue
						if projections.has(candidate) and projections[candidate].distance <= distance:
							continue
						projections[candidate] = {"arc": arc + a.distance_to(nearest), "lateral": (sample.point - nearest).dot(right), "radius": sample.radius, "distance": distance}
			arc += a.distance_to(b)
		var ordered: Array = projections.values()
		ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.arc < b.arc)
		var gap := arc
		var bypass := half_width * 2.0
		var nearest_distance := 0.0
		if not ordered.is_empty():
			gap = float(ordered[0].arc)
			for index in range(1, ordered.size()):
				gap = maxf(gap, float(ordered[index].arc) - float(ordered[index - 1].arc))
			gap = maxf(gap, arc - float(ordered.back().arc))
			var head := 0
			var nearest_cursor := 0
			var distance := 0.0
			while distance <= arc:
				while nearest_cursor + 1 < ordered.size() and float(ordered[nearest_cursor + 1].arc) < distance:
					nearest_cursor += 1
				var closest := INF
				var before := nearest_cursor
				while before >= 0 and distance - float(ordered[before].arc) <= closest:
					var candidate: Dictionary = ordered[before]
					closest = minf(closest, Vector2(float(candidate.arc) - distance, candidate.lateral).length())
					before -= 1
				var after := nearest_cursor + 1
				while after < ordered.size() and float(ordered[after].arc) - distance <= closest:
					var candidate: Dictionary = ordered[after]
					closest = minf(closest, Vector2(float(candidate.arc) - distance, candidate.lateral).length())
					after += 1
				nearest_distance = maxf(nearest_distance, closest)
				while head < ordered.size() and float(ordered[head].arc) + float(ordered[head].radius) + 1.5 < distance:
					head += 1
				var blocked: Array[Vector2] = []
				var cursor := head
				while cursor < ordered.size() and float(ordered[cursor].arc) - float(ordered[cursor].radius) - 1.5 <= distance:
					var entry: Dictionary = ordered[cursor]
					blocked.append(Vector2(maxf(-half_width, entry.lateral - entry.radius), minf(half_width, entry.lateral + entry.radius)))
					cursor += 1
				blocked.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
				var edge := -half_width
				var widest := 0.0
				for interval in blocked:
					widest = maxf(widest, interval.x - edge)
					edge = maxf(edge, interval.y)
				widest = maxf(widest, half_width - edge)
				bypass = minf(bypass, widest)
				distance += 3.0
		maximum_gap = maxf(maximum_gap, gap)
		minimum_bypass = minf(minimum_bypass, bypass)
		var evidence := {
			"street": street_index,
			"length_m": arc,
			"objects": ordered.size(),
			"first_object_m": ordered[0].arc if not ordered.is_empty() else -1.0,
			"end_clear_m": arc - float(ordered.back().arc) if not ordered.is_empty() else arc,
			"maximum_gap_m": gap,
			"sampled_maximum_nearest_m": nearest_distance if not ordered.is_empty() else -1.0,
			"minimum_bypass_m": bypass
		}
		roads.append(evidence)
		_check(not ordered.is_empty() and gap <= 60.0, "Every street has frequent collidable objects", evidence)
		_check(bypass >= 3.2, "Street cross-sections retain a driveable bypass", evidence)
	_check(districts.has("Market Square") and districts.has("Cannery Row") and districts.has("Orchard Lane"), "All districts contain loose objects", {"districts": districts})
	density = {"total": samples.size(), "counts": counts, "districts": districts, "maximum_gap_m": maximum_gap, "minimum_bypass_m": minimum_bypass, "roads": roads}
	print("Port Alder density: %s" % JSON.stringify(density))


func _verify_fixed_clearance() -> void:
	scenario = "Loose object placement"
	var space := game.track.get_world_3d().direct_space_state
	var overlaps: Array[Dictionary] = []
	for index in game.track.road_props.size():
		var prop: RigidBody3D = game.track.road_props[index]
		var pose: Transform3D = game.track._prop_starts[index]
		for child in prop.get_children():
			if child is CollisionShape3D and not child.disabled:
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = child.shape
				query.transform = game.track.global_transform * pose * child.transform
				query.margin = 0.0
				query.exclude = [prop.get_rid()]
				for hit: Dictionary in space.intersect_shape(query, 32):
					var collider: Node = hit.collider
					if collider.is_in_group("port_alder_buildings") or collider.is_in_group("port_alder_tree_trunks") or collider.is_in_group("port_alder_street_furniture") or collider.is_in_group("port_alder_landmarks"):
						overlaps.append({"prop": prop.name, "fixed_body": collider.name, "point": str(pose.origin)})
	_check(overlaps.is_empty(), "Placed loose objects clear fixed walls, tree trunks and street furniture", {"overlaps": overlaps, "objects": game.track.road_props.size()})


func _verify_building() -> void:
	scenario = "Building collision and escape"
	var lots: Array[Dictionary] = Layout.lots()
	var lot: Dictionary
	for candidate in lots:
		if candidate.kind == "home":
			lot = candidate
			break
	assert(not lot.is_empty())
	var basis := Basis(Vector3.UP, float(lot.yaw))
	var center := Vector3(lot.point.x, 0.0, lot.point.y)
	var wall_z := float(lot.size.z) * 0.5
	await _place(center + basis * Vector3(0.0, 0.76, wall_z + 16.0), float(lot.yaw))
	impact = 0.0
	var minimum_z := INF
	Input.action_press("accelerate")
	for frame in range(240):
		await physics_frame
		minimum_z = minf(minimum_z, (basis.inverse() * (game.car.global_position - center)).z)
	Input.action_release("accelerate")
	_check(minimum_z > wall_z + 0.3 and minimum_z < wall_z + 4.0 and impact > 1.8, "Native building collision blocks the accelerating car", {"front_wall_z": wall_z, "closest_car_z": minimum_z, "impact_mps": impact})
	await _brake()
	var before := game.car.global_position
	Input.action_press("reverse")
	await _frames(120)
	Input.action_release("reverse")
	_check(game.car.reverse_gear, "Reverse pedal selects backward drive against the building")
	var escape := (game.car.global_position - before).dot(basis.z)
	_check(escape > 3.0, "Reverse backs clear of the building", {"escape_m": escape})
	await _brake()


func _verify_shoulder() -> void:
	scenario = "Road shoulder"
	await _place(Vector3(0.0, 0.76, 190.0), -PI * 0.5)
	Input.action_press("accelerate_third")
	await _frames(150)
	Input.action_release("accelerate_third")
	_check(game.car.global_position.x > 20.0 and game.car.grounded and game.car.global_position.y > 0.4, "Car crosses the pavement edge into open terrain", {"position": str(game.car.global_position), "speed_kph": game.car.speed_kph})
	await _brake()


func _verify_props() -> void:
	var checked: Array[String] = []
	var props: Array[Dictionary] = Layout.props()
	for index in props.size():
		var item := props[index]
		if checked.has(item.kind):
			continue
		checked.append(item.kind)
		scenario = "Impact " + item.kind
		game.hud.restart_requested.emit()
		await _frames(45)
		var prop: RigidBody3D
		for body: RigidBody3D in game.track.road_props:
			if Vector2(body.global_position.x, body.global_position.z).distance_to(item.point) < 0.15:
				prop = body
				break
		assert(prop != null)
		var initial := prop.global_position
		var initial_visual: Transform3D
		if _has_renderer:
			initial_visual = _prop_visual_pose(prop)
		var basis := Basis(Vector3.UP, float(item.yaw))
		await _place(Vector3(initial.x, 0.76, initial.z) + basis.z * 6.5, float(item.yaw))
		impact = 0.0
		Input.action_press("accelerate", 0.18)
		var displacement := 0.0
		var visual_displacement := 0.0
		for frame in range(180):
			await physics_frame
			displacement = maxf(displacement, prop.global_position.distance_to(initial))
			if _has_renderer:
				visual_displacement = maxf(visual_displacement, _prop_visual_pose(prop).origin.distance_to(initial_visual.origin))
		Input.action_release("accelerate")
		_check(displacement > 0.7 and impact > 1.8, "Car physically displaces " + item.kind, {"displacement_m": displacement, "impact_mps": impact})
		if _has_renderer:
			_check(visual_displacement > 0.7, "Rendered object moves with the struck " + item.kind, {"visual_displacement_m": visual_displacement})
		game.hud.restart_requested.emit()
		await _frames(45)
		var restored := prop.global_position.distance_to(initial)
		_check(restored < 0.15 and prop.linear_velocity.length() < 0.1 and prop.angular_velocity.length() < 0.1, "Restart restores " + item.kind, {"error_m": restored})
		if _has_renderer:
			var restored_visual := _prop_visual_pose(prop)
			_check(restored_visual.origin.distance_to(initial_visual.origin) < 0.15 and restored_visual.origin.distance_to(prop.global_position) < 0.03 and restored_visual.basis.get_rotation_quaternion().angle_to(prop.global_basis.get_rotation_quaternion()) < 0.03, "Rendered object resets with the " + item.kind)
	_check(checked.has("cone") and checked.has("crate") and checked.has("drum") and checked.has("sign") and checked.has("tire"), "All five obstacle types have been driven into")


func _verify_pause_and_recovery() -> void:
	scenario = "Pause and ocean recovery"
	game.hud.restart_requested.emit()
	await _frames(45)
	var prop: RigidBody3D = game.track.road_props[0]
	prop.sleeping = false
	prop.linear_velocity = Vector3(2.0, 0.0, 1.0)
	await _frames(2)
	game.hud.pause_requested.emit()
	var paused_position := prop.global_position
	var paused_car := game.car.global_position
	await _frames(90)
	_check(not game.running and prop.global_position.distance_to(paused_position) < 0.01 and game.car.global_position.distance_to(paused_car) < 0.01, "Pause freezes the car and movable props")
	game.hud.start_requested.emit()
	await _frames(15)
	_check(game.running and game.free_drive, "Resume stays in free drive")
	await _place(Vector3(1000.0, -9.0, 1000.0), 0.0, 3)
	await _frames(60)
	_check(game.running and game.free_drive and game.car.global_position.distance_to(Layout.SPAWN) < 3.0 and game.car.grounded, "Ocean fall restores a drivable town spawn", {"position": str(game.car.global_position)})
	_check(not game.finished and game.lap_time == 0.0, "Exploration produces no race completion or split")


func _verify_vehicle_selection() -> void:
	for vehicle in RacingGame.STANDARD_VEHICLE_IDS.size():
		scenario = "Free drive / " + RacingGame.VEHICLE_NAMES[vehicle]
		_check(game.vehicle_index == vehicle and game.car.vehicle_index == vehicle and game.running and game.free_drive
			and game.track.name == &"PortAlder", "Selected vehicle is driving in town")
		await _frames(45)
		var initial := game.car.global_position
		var backward := game.car.global_basis.z
		Input.action_press("reverse")
		await _frames(100)
		Input.action_release("reverse")
		var distance := (game.car.global_position - initial).dot(backward)
		_check(game.car.reverse_gear and distance > 2.0, "Selected vehicle reverses physically", {"vehicle": RacingGame.VEHICLE_IDS[vehicle], "distance_m": distance})
		await _brake()
		var stopped := game.car.global_position
		Input.action_press("accelerate")
		await _frames(45)
		Input.action_release("accelerate")
		_check(not game.car.reverse_gear and (stopped - game.car.global_position).dot(backward) > 0.3, "Forward pedal drives the stopped vehicle forward")
		if RaceAudio.SIRENS.has(RacingGame.VEHICLE_IDS[vehicle]):
			game.hud.siren_requested.emit()
			_check(game.siren_on and game.audio._siren.playing, "Responder siren operates during exploration")
			game.hud.siren_requested.emit()
			_check(not game.siren_on and not game.audio._siren.playing, "Responder siren switches off")
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
		_check(game.free_drive and not game.running, "Pause opens the town Garage")
		game.hud.vehicle_requested.emit()
		if vehicle + 1 == RacingGame.STANDARD_VEHICLE_IDS.size():
			_check(RacingGame.VEHICLE_IDS[game.car.vehicle_index] == "delivery_scooter" and game.track is RacingGame.MetroCity,
				"Selecting the scooter leaves Port Alder before previewing it")
			game.hud.vehicle_requested.emit()
		_check(game.vehicle_index == (vehicle + 1) % RacingGame.STANDARD_VEHICLE_IDS.size() and game.free_drive
			and game.track.name == &"PortAlder", "Town Garage changes the selected vehicle")
		game.hud.start_requested.emit()
		await _frames(2)


func _verify_metro_only() -> void:
	var scooter := RacingGame.VEHICLE_IDS.find("delivery_scooter")
	for destination: String in ["PortAlder", "CopperBasin", "PinePass", "SunlitRoom", "AlderValeRailway", "ZhushanStreets"]:
		scenario = "Scooter Garage to " + destination
		game.hud.vehicle_previous_requested.emit()
		_check(game.car.vehicle_index == scooter and game.hud._metro_duty_button.is_visible_in_tree(), "Scooter offers Metro Duty")
		game.hud._metro_duty_button.pressed.emit()
		await _frames(2)
		_check(game.running and game.track is RacingGame.MetroCity and game.car.vehicle_index == scooter, "Metro Duty resumes scooter driving in Metro City")
		game.hud.pause_requested.emit()
		game.hud._pause_garage.pressed.emit()
		_check(game.hud._free_drive_button.is_visible_in_tree() and game.car.vehicle_index == scooter, "Garage opens with the scooter selected")
		game.hud._free_drive_button.pressed.emit()
		var choice := game.hud._pages["free_drive_select"].get_node(NodePath(destination)) as Button
		_check(choice.is_visible_in_tree() and not choice.disabled, "The destination is available")
		choice.pressed.emit()
		await _frames(35)
		_check(game.track.name == StringName(destination) and game.running and game.free_drive and game.duty == null
			and game.vehicle_index == 0 and game.car.vehicle_index == 0 and game.car.grounded, "The pickup replaces the scooter on the chosen map")
		game.hud.pause_requested.emit()
		game.hud._pause_garage.pressed.emit()
		_check(game.hud._overlay_kind == "start" and game.car.vehicle_index == 0, "The destination Garage keeps the pickup")


func _place(point: Vector3, yaw: float, settle: int = 45) -> void:
	Input.action_release("accelerate")
	Input.action_release("brake")
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	game.car.reset_to(Transform3D(Basis(Vector3.UP, yaw), point))
	await _frames(settle)


func _brake() -> void:
	Input.action_release("accelerate")
	Input.action_press("brake")
	await _frames(90)
	Input.action_release("brake")
	_check(game.car.speed_kph < 1.0, "Brake stops the car")


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _collision(speed: float, _direction: Vector3) -> void:
	impact = maxf(impact, speed)


func _prop_visual_pose(prop: RigidBody3D) -> Transform3D:
	var batch: MultiMeshInstance3D = prop.get("render_batch")
	var slot: int = prop.get("render_slot")
	return batch.global_transform * batch.multimesh.get_instance_transform(slot)


func _check(condition: bool, message: String, data: Dictionary = {}) -> void:
	observations.append({"scenario": scenario, "check": message, "passed": condition, "data": data})
	if not condition:
		push_error("%s / %s %s" % [scenario, message, str(data)])
		failures += 1
