extends SceneTree

var game: Node
var failures := 0
var observations: Array[Dictionary] = []
var scenario := "Rail alignment"
var record_path := ""
var network_script: Script


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	network_script = load("res://scripts/alder_rail_network.gd")
	_verify_stations()
	_verify_alignment()
	_verify_turnouts()
	_verify_occupied_points()
	_verify_trailing_springs()
	_verify_long_running_routes()
	_verify_look()
	await _verify_game()
	OS.delay_msec(120)
	await process_frame
	var report := FileAccess.open("res://build/railway-smoke.json", FileAccess.WRITE)
	assert(report != null)
	report.store_string(JSON.stringify({"failures": failures, "observations": observations}, "\t"))
	report.close()
	print("%s Alder Vale Railway: %d observations, %d failures" % ["PASS" if failures == 0 else "FAIL", observations.size(), failures])
	quit(0 if failures == 0 else 1)


func _verify_stations() -> void:
	var network: RefCounted = network_script.new()
	_check(network.stations.size() == 6, "Six passenger stations are available")
	var next: Dictionary = network.next_station(false)
	_check(next.station_id == "orchard" and roundi(next.distance_m) == 308, "Forward spawn preview is Orchard at 308m", next)
	network.throw_points(false)
	next = network.next_station(false)
	_check(next.station_id == "kiln" and roundi(next.distance_m) == 369, "Station preview immediately follows changed West Points", next)
	network.reset()
	next = network.next_station(true)
	_check(next.station_id == "quay" and roundi(next.distance_m) == 418, "Reverse spawn preview is North Quay at 418m", next)
	network.throw_points(true)
	next = network.next_station(true)
	_check(next.station_id == "reed" and roundi(next.distance_m) == 534, "Reverse preview follows the Harbour West turnout to Reed Cut", next)
	network.reset()
	network.move_train(58.0)
	network.selected[0] = true
	var route = network.get("_route").duplicate()
	var selected = network.selected.duplicate()
	_check(network.next_station(false).station_id == "orchard", "Front occupancy retains the committed station route")
	for iteration in 20:
		network.next_station(false)
		network.next_station(true)
	_check(route == network.get("_route") and selected == network.selected, "Station queries preserve route and point state")


func _verify_alignment() -> void:
	var network: RefCounted = network_script.new()
	_check(network.curves.size() == 6 and network.selected.size() == 4, "Six rail alignments and four independent point switches")
	var total := 0.0
	for edge in network.curves.size():
		var curve: Curve3D = network.curves[edge]
		var length := curve.get_baked_length()
		total += length
		var start: Vector3 = curve.sample_baked(0.0, true)
		var end: Vector3 = curve.sample_baked(length, true)
		var first: Vector3 = network.junction_position(network.EDGE_START[edge])
		var last: Vector3 = network.junction_position(network.EDGE_END[edge])
		_check(start.distance_to(first) < 0.001 and end.distance_to(last) < 0.001, "Rail endpoints meet their actual switch coordinates", {"edge": edge, "length_m": length})
		var samples := curve.get_baked_points()
		var maximum_height_error := 0.0
		for point in samples:
			maximum_height_error = maxf(maximum_height_error, absf(point.y - 0.32))
		_check(length > 250.0 and maximum_height_error < 0.0001, "Railway has broad, level traversable alignments", {"edge": edge, "height_error_m": maximum_height_error})
	_check(total > 2500.0, "The connected railway offers kilometres of scenery", {"total_unique_track_m": total})
	var a: Curve3D = network.curves[2]
	var b: Curve3D = network.curves[5]
	var crossings: Array[Vector2] = []
	var a_points := a.get_baked_points()
	var b_points := b.get_baked_points()
	for index in range(0, a_points.size() - 6, 6):
		var first := Vector2(a_points[index].x, a_points[index].z)
		var second := Vector2(a_points[index + 6].x, a_points[index + 6].z)
		for other in range(0, b_points.size() - 6, 6):
			var third := Vector2(b_points[other].x, b_points[other].z)
			var fourth := Vector2(b_points[other + 6].x, b_points[other + 6].z)
			var crossing: Variant = Geometry2D.segment_intersects_segment(first, second, third, fourth)
			if crossing == null:
				continue
			var unique := true
			for found in crossings:
				if found.distance_to(crossing) < 3.0:
					unique = false
			if unique:
				crossings.append(crossing)
	_check(crossings.size() == 2, "Two genuine at-grade intersections exist between the inland cuts", {"crossings": crossings.map(func(point: Vector2) -> String: return str(point))})
	for edge in [2, 5]:
		network.reset()
		var target := 0 if edge == 2 else 2
		_check(_approach(network, target, false), "Reach the crossing route's facing turnout", {"target": target})
		if network.upcoming(false).branch != edge:
			network.throw_points(false)
		for metre in range(150):
			if network.edge_at() == edge:
				break
			network.move_train(1.0)
		_check(network.edge_at() == edge, "Enter the selected crossing alignment", {"edge": edge})
		var changed_at_crossing := false
		var sampled := 0
		for step in range(int(network.lengths[edge]) - 3):
			network.move_train(1.0)
			var pose: Transform3D = network.pose_at()
			for crossing in crossings:
				if Vector2(pose.origin.x, pose.origin.z).distance_to(crossing) < 5.0:
					sampled += 1
					changed_at_crossing = changed_at_crossing or network.edge_at() != edge
		_check(sampled >= 12 and not changed_at_crossing, "Train remains on its own rails through both diamonds", {"edge": edge, "samples_near_crossings": sampled})


func _verify_turnouts() -> void:
	scenario = "Switch choices in both driving directions"
	for target in range(4):
		var reverse := target == 1 or target == 3
		var sign_of_travel := -1.0 if reverse else 1.0
		for alternate in [false, true]:
			var network: RefCounted = network_script.new()
			_check(_approach(network, target, reverse), "Approach a facing switch along the actual railway", {"point": target, "reverse": reverse})
			var before: Dictionary = network.upcoming(reverse)
			var branches: Vector2i = network.branch_edges(target)
			var expected := branches.y if alternate else branches.x
			if int(before.branch) != expected:
				var thrown: int = network.throw_points(reverse)
				_check(thrown == target, "Function action changes the nearest reachable facing switch", {"point": target, "distance_m": before.distance})
			var selected: Dictionary = network.upcoming(reverse)
			_check(int(selected.branch) == expected, "The indicated destination agrees with the selected point state", {"point": target, "edge": expected, "reverse": reverse})
			var distance := 0.0
			var largest_step := 0.0
			var largest_heading_change := 0.0
			var last: Transform3D = network.pose_at()
			while distance < float(before.distance) + 42.0:
				network.move_train(sign_of_travel)
				var pose: Transform3D = network.pose_at()
				largest_step = maxf(largest_step, pose.origin.distance_to(last.origin))
				largest_heading_change = maxf(largest_heading_change, pose.basis.z.angle_to(last.basis.z))
				last = pose
				distance += 1.0
			var coach_edge: int = network.edge_at(-12.0)
			_check(network.edge_at() == expected and coach_edge == expected, "Locomotive and coach take the chosen branch", {"point": target, "reverse": reverse, "expected_edge": expected, "loco_edge": network.edge_at(), "coach_edge": coach_edge})
			_check(largest_step <= 1.02 and largest_heading_change < deg_to_rad(8.0), "Passing a turnout preserves position and heading continuity", {"point": target, "reverse": reverse, "largest_step_m": largest_step, "largest_heading_change_deg": rad_to_deg(largest_heading_change)})


func _verify_occupied_points() -> void:
	scenario = "Consist retention and reversible traversal"
	for reverse in [false, true]:
		var network: RefCounted = network_script.new()
		var point := 3 if reverse else 0
		var direction := -1.0 if reverse else 1.0
		_check(_approach(network, point, reverse), "Reach points for the coach lock test", {"reverse": reverse})
		var approaching: Dictionary = network.upcoming(reverse)
		network.move_train(direction * (float(approaching.distance) - 30.0))
		var route: Array[Transform3D] = [network.pose_at()]
		for metre in range(34):
			network.move_train(direction)
			route.append(network.pose_at())
		var point_before: bool = network.selected[point]
		var before: Transform3D = network.pose_at(-12.0)
		var thrown: int = network.throw_points(reverse)
		var after: Transform3D = network.pose_at(-12.0)
		_check(thrown != point and network.selected[point] == point_before, "A turnout beneath the consist is protected while another switch remains usable", {"occupied_point": point, "changed_point": thrown, "reverse": reverse})
		_check(before.origin.distance_to(after.origin) < 0.00001 and before.basis.is_equal_approx(after.basis), "Changing points leaves the coach on the rails it occupied")
		var maximum_retrace_error := 0.0
		for metre in range(33, -1, -1):
			network.move_train(-direction)
			var pose: Transform3D = network.pose_at()
			maximum_retrace_error = maxf(maximum_retrace_error, pose.origin.distance_to(route[metre].origin))
		_check(maximum_retrace_error < 0.002, "Reversing across occupied points retraces the same physical alignment", {"reverse": reverse, "maximum_retrace_error_m": maximum_retrace_error})


func _verify_long_running_routes() -> void:
	scenario = "Sustained railway traversal"
	for reverse in [false, true]:
		var network: RefCounted = network_script.new()
		var direction := -1.0 if reverse else 1.0
		var visited := {}
		var maximum_step := 0.0
		var maximum_off_rail := 0.0
		var last: Transform3D = network.pose_at()
		var last_changed := -1
		for step in range(3200):
			var next: Dictionary = network.upcoming(reverse)
			if float(next.distance) < 55.0 and float(next.distance) > 45.0 and int(next.id) != last_changed:
				network.throw_points(reverse)
				last_changed = int(next.id)
			if float(next.distance) > 100.0:
				last_changed = -1
			network.move_train(direction * 5.0)
			var pose: Transform3D = network.pose_at()
			visited[network.edge_at()] = true
			maximum_step = maxf(maximum_step, pose.origin.distance_to(last.origin))
			last = pose
			if step % 9 == 0:
				for offset in [-18.0, -12.0, 0.0, 6.0]:
					var sample: Transform3D = network.pose_at(offset)
					var curve: Curve3D = network.curves[network.edge_at(offset)]
					var on_track := curve.get_closest_point(sample.origin)
					maximum_off_rail = maxf(maximum_off_rail, on_track.distance_to(sample.origin))
		_check(visited.size() == 6, "A sustained trip visits every return, outer line and crossing cut", {"reverse": reverse, "visited_edges": visited.keys(), "travel_m": 16000})
		_check(maximum_step <= 5.02 and maximum_off_rail < 0.02, "All train extremities remain on connected rails over sixteen kilometres", {"reverse": reverse, "maximum_step_m": maximum_step, "maximum_off_rail_m": maximum_off_rail})


func _verify_trailing_springs() -> void:
	scenario = "Trailing spring point alignment"
	for reverse in [false, true]:
		for alternate in [false, true]:
			var network: RefCounted = network_script.new()
			network.selected.assign([not alternate, alternate, not alternate, alternate] if reverse else [alternate, not alternate, alternate, not alternate])
			var points := [0, 2] if reverse else [1, 3]
			var found := {}
			var direction := -1.0 if reverse else 1.0
			for metre in range(2500):
				var edge: int = network.edge_at()
				if edge in [1, 2, 4, 5]:
					var end_point: int = network.EDGE_START[edge] if reverse else network.EDGE_END[edge]
					var position: Vector3 = network.pose_at().origin
					var distance := position.distance_to(network.junction_position(end_point))
					if distance < (17.0 if reverse else 5.0) and not found.has(end_point):
						found[end_point] = true
						_check(network.selected[end_point] == alternate, "Arriving wheels spring the trailing point to the branch under the consist", {"point": end_point, "incoming_edge": edge, "reverse": reverse, "alternate": alternate, "distance_m": distance})
				network.move_train(direction)
				if found.size() == 2:
					break
			_check(found.has(points[0]) and found.has(points[1]), "Both trailing junctions physically align on the trip", {"reverse": reverse, "alternate": alternate, "observed_points": found.keys()})


func _approach(network: RefCounted, target: int, reverse: bool) -> bool:
	var direction := -1.0 if reverse else 1.0
	for step in range(1200):
		var next: Dictionary = network.upcoming(reverse)
		if int(next.id) == target and float(next.distance) > 30.0 and float(next.distance) < 75.0:
			return true
		network.move_train(direction * 5.0)
	return false


func _verify_look() -> void:
	scenario = "Gravity scenery looking"
	var look_script: Script = load("res://scripts/alder_rail_look.gd")
	if look_script == null:
		_check(false, "The dedicated gravity scenery controller loads")
		return
	var neutral := Vector3(0, -8, -5).normalized() * 9.81
	for opposite in [false, true]:
		var look: RefCounted = look_script.new()
		var gravity := _opposite_gravity(neutral, opposite)
		_sample_look(look, gravity, opposite)
		_check(absf(look.yaw) < 0.001 and absf(look.pitch) < 0.001, "First valid posture centres the scenic view", {"opposite_bottom": opposite})
		for angle in [-20.0, 20.0]:
			_sample_look(look, _opposite_gravity(neutral.rotated(Vector3.BACK, deg_to_rad(angle)), opposite), opposite)
			_check(look.yaw * angle > 0.01, "Tilting toward either hand looks to the same scenery side", {"opposite_bottom": opposite, "tilt_deg": angle, "yaw_deg": rad_to_deg(look.yaw)})
		_sample_look(look, gravity, opposite)
		var raised := neutral.rotated(Vector3.RIGHT, deg_to_rad(-15.0))
		_sample_look(look, _opposite_gravity(raised, opposite), opposite)
		_check(look.pitch > deg_to_rad(2.0), "Raising the held viewing direction looks toward the sky", {"opposite_bottom": opposite, "pitch_deg": rad_to_deg(look.pitch)})
		var lowered := neutral.rotated(Vector3.RIGHT, deg_to_rad(15.0))
		_sample_look(look, _opposite_gravity(lowered, opposite), opposite)
		_check(look.pitch < deg_to_rad(-2.0), "Lowering the held viewing direction looks toward the rails", {"opposite_bottom": opposite, "pitch_deg": rad_to_deg(look.pitch)})
		var before := Vector2(look.yaw, look.pitch)
		_sample_look(look, Vector3(0, 0, -9.81), opposite)
		_check(before.distance_to(Vector2(look.yaw, look.pitch)) < 0.001, "A flat tablet holds the last usable view", {"opposite_bottom": opposite})
		_sample_look(look, _opposite_gravity(raised, opposite), opposite)
		look.center()
		_check(absf(look.yaw) < 0.001 and absf(look.pitch) < 0.001, "Centre view immediately recentres the camera")
		_sample_look(look, _opposite_gravity(raised, opposite), opposite)
		_check(absf(look.yaw) < 0.001 and absf(look.pitch) < 0.001, "Recentring stores the current physical posture")
		for turning_direction: float in [-1.0, 1.0]:
			look = look_script.new()
			_sample_look(look, gravity, opposite)
			var turn_rate := gravity.normalized() * deg_to_rad(10.0) * turning_direction
			for frame in range(120):
				look.sample_gravity(gravity, turn_rate, opposite, 1.0 / 60.0)
			_check(look.yaw * turning_direction > deg_to_rad(15.0), "Turning the tablet around gravity pans the view without needing a steering tilt", {"opposite_bottom": opposite, "direction": turning_direction, "yaw_deg": rad_to_deg(look.yaw)})
			look.center()
			var residual_drift := gravity.normalized() * deg_to_rad(0.1)
			for frame in range(120):
				look.sample_gravity(gravity, residual_drift, opposite, 1.0 / 60.0)
			_check(absf(look.yaw) < 0.001, "A stationary gyro noise floor does not accumulate camera drift", {"opposite_bottom": opposite})
	var motion := MotionControls.new()
	for sample in [[119.0, false], [120.0, false], [121.0, true], [90.0, true], [60.0, true], [59.0, false]]:
		var angle := deg_to_rad(float(sample[0]))
		motion.update_from_gravity(Vector3(sin(angle), -cos(angle), 0) * 9.81)
		_check(motion.opposite_bottom == sample[1], "The existing landscape edge follows the strict 120 degree rule", {"angle_deg": sample[0]})


func _sample_look(look: RefCounted, gravity: Vector3, opposite: bool) -> void:
	for frame in range(180):
		look.sample_gravity(gravity, Vector3.ZERO, opposite, 1.0 / 60.0)


func _opposite_gravity(gravity: Vector3, opposite: bool) -> Vector3:
	return Vector3(-gravity.x, -gravity.y, gravity.z) if opposite else gravity


func _verify_game() -> void:
	scenario = "Real Garage railway lifecycle"
	game = load("res://scenes/main.tscn").instantiate()
	record_path = "res://build/railway-smoke-%d.cfg" % OS.get_process_id()
	game.record_path = record_path
	root.add_child(game)
	await _frames(2)
	game.hud.vehicle_requested.emit()
	game.hud.course_requested.emit()
	var selection := Vector3i(game.course_index, game.vehicle_index, game.event_index)
	game.hud.railway_requested.emit()
	await _frames(3)
	_check(game.railway != null, "The normal Garage boards the passenger railway")
	var rail: Node = game.railway
	var spawn: Transform3D = rail.network.pose_at()
	_check(not rail.paused and not rail.reverse and is_zero_approx(rail.speed_mps), "The train begins stopped and faces forward")
	_check(rail.hud.get_node("RailDeck/RailMap").station_positions.size() == 6, "The map plots all six stations")
	await _verify_train_notches(rail, spawn)
	var cab_before: bool = rail.cab_view
	rail.hud.view_requested.emit()
	_check(rail.cab_view != cab_before, "View action changes between cab and exterior")
	rail.hud.horn_requested.emit()
	rail.hud.center_requested.emit()
	rail.hud.restart_requested.emit()
	_check(not rail.reverse and is_zero_approx(rail.speed_mps) and rail.network.pose_at().origin.distance_to(spawn.origin) < 0.01, "Restart restores the stopped train and default rail alignment")
	var path_before: Transform3D = rail.network.pose_at()
	Input.action_press("steer_right")
	Input.action_press("roll_right")
	await _frames(45)
	Input.action_release("steer_right")
	Input.action_release("roll_right")
	_check(rail.network.pose_at().origin.distance_to(path_before.origin) < 0.0001, "Looking and road steering leave the stopped train on its track")
	rail.set_process(false)
	rail.controls.visual_roll = 0.0
	for reverse_view in [false, true]:
		rail.reverse = reverse_view
		for cab_view in [false, true]:
			if rail.cab_view != cab_view:
				rail.hud.view_requested.emit()
			rail.look.yaw = 0.0
			rail.look.pitch = 0.0
			rail._update_camera()
			var neutral_camera: Basis = rail.camera.global_basis
			var camera_case := {"reverse": reverse_view, "cab_view": cab_view}
			rail.look.yaw = deg_to_rad(25.0)
			rail._update_camera()
			_check((-rail.camera.global_basis.z).dot(neutral_camera.x) > 0.3, "Positive scenery yaw visibly turns the actual camera toward the right", camera_case)
			rail.look.yaw = deg_to_rad(-25.0)
			rail._update_camera()
			_check((-rail.camera.global_basis.z).dot(neutral_camera.x) < -0.3, "Negative scenery yaw visibly turns the actual camera toward the left", camera_case)
			rail.look.yaw = 0.0
			rail.look.pitch = deg_to_rad(20.0)
			rail._update_camera()
			_check((-rail.camera.global_basis.z).dot(neutral_camera.y) > 0.3, "Positive scenery pitch visibly raises the actual camera", camera_case)
			rail.look.pitch = deg_to_rad(-20.0)
			rail._update_camera()
			_check((-rail.camera.global_basis.z).dot(neutral_camera.y) < -0.3, "Negative scenery pitch visibly lowers the actual camera", camera_case)
	rail._restart()
	rail._toggle_doors()
	await _frames(60)
	rail.hud.garage_requested.emit()
	await _frames(3)
	_check(game.railway == null and not game.running and not game.free_drive, "Garage action exits the railway to normal event selection")
	_check(Vector3i(game.course_index, game.vehicle_index, game.event_index) == selection, "Returning preserves the selected road car, course and event")
	game.hud.railway_requested.emit()
	await _frames(3)
	_check(game.railway.service.onboard.is_empty() and game.railway.service.fare_total == 0 and game.railway.drive_notch == 0 and game.railway.service.phase == game.railway.Service.Phase.CLOSED, "Reboarding from Garage starts a new empty operation")
	game.railway.hud.garage_requested.emit()
	await _frames(3)
	game.hud.free_drive_requested.emit()
	await _frames(3)
	_check(game.free_drive and game.running and game.railway == null, "Existing Free Drive still enters the open car map")
	game.queue_free()
	await _frames(2)
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)


func _verify_train_notches(rail: Node, spawn: Transform3D) -> void:
	scenario = "Railway notches and passenger operation"
	var throttle: Control = rail.hud.get_node("RailDeck/Throttle")
	var points: Button = rail.hud.get_node("RailDeck/Points")
	for opposite: bool in [true, false]:
		var transform := throttle.get_global_transform_with_canvas()
		var f1 := Vector2(throttle.size.x * 0.5, 14.0 + 7.0 / 11.0 * (throttle.size.y - 28.0))
		_touch(2, transform * f1, true)
		_check(rail.drive_notch == 1, "Touch selects F1")
		rail.hud.set_opposite_bottom(opposite)
		var at := points.get_global_transform_with_canvas() * (points.size * 0.5)
		var previous: int = rail.network.upcoming(false).branch
		_touch(5, at, true)
		_touch(5, at, false)
		_check(rail.drive_notch == 1 and rail.network.upcoming(false).branch != previous, "A second finger changes points without altering the captured notch", {"opposite": opposite})
		_drag(2, transform * Vector2(throttle.size.x * 0.5, 14.0))
		_check(rail.drive_notch == 8, "Press-time coordinates survive a HUD flip")
		_touch(2, transform * f1, false)
		_check(rail.drive_notch == 8, "Releasing throttle retains selected notch")
	rail.hud.set_opposite_bottom(false)
	rail._restart()
	_key(KEY_W)
	_key(KEY_W, true)
	_check(rail.drive_notch == 1, "Keyboard repeat leaves one W press at F1")
	_key(KEY_S)
	_check(rail.drive_notch == 0, "Keyboard S decreases one notch")
	_key(KEY_W)
	_key(KEY_X)
	_check(rail.drive_notch == 0, "Keyboard X selects zero immediately")
	_key(KEY_O)
	_key(KEY_O, true)
	_check(rail.service.phase != rail.Service.Phase.CLOSED, "Door keyboard repeat toggles only once")
	_key(KEY_O)
	rail.set_drive_notch(1)
	await _frames(1)
	_check(rail.speed_mps > 0.0 and rail.speed_mps < 5.0 / 3.6, "F1 accelerates over actual physical frames")
	await _frames(60)
	_check(is_equal_approx(rail.speed_mps * 3.6, 5.0), "F1 reaches five kilometres per hour within one second")
	var forward_eye: Vector3 = rail.stock.coach.to_local(rail.camera.global_position)
	_check(forward_eye.y > 5.0 and forward_eye.z > rail.network.REAR_EXTENT + rail.Stock.COACH_OFFSET, "Forward chase follows above and behind the coach")
	rail.set_drive_notch(4)
	await _frames(240)
	var fast: float = rail.speed_mps
	rail.set_drive_notch(1)
	await _frames(1)
	_check(rail.speed_mps < fast and rail.speed_mps > 5.0 / 3.6, "F4 to F1 slows smoothly")
	rail.set_drive_notch(-1)
	var stopped_forward := false
	for frame in range(240):
		await _frames(1)
		if rail.speed_mps == 0.0 and not rail.reverse:
			stopped_forward = true
		if rail.reverse:
			break
	_check(stopped_forward and rail.reverse, "Direction reversal has an exact stationary frame in the old direction")
	await _frames(60)
	_check(is_equal_approx(rail.speed_mps * 3.6, 5.0), "R1 reaches its reverse target")
	var reverse_eye: Vector3 = rail.stock.locomotive.to_local(rail.camera.global_position)
	_check(reverse_eye.y > 5.0 and reverse_eye.z < -rail.network.FRONT_EXTENT, "Reverse chase follows above and behind the locomotive")
	Input.action_press("brake")
	await _frames(60)
	_check(rail.speed_mps == 0.0 and rail.drive_notch == -1 and rail.reverse, "Independent brake stops train while retaining notch and direction")
	Input.action_release("brake")
	await _frames(60)
	_check(rail.speed_mps > 1.0 and rail.reverse, "Brake release resumes selected target")
	for notification: int in [-1, Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED, -2]:
		var before: Transform3D = rail.network.pose_at()
		var speed: float = rail.speed_mps
		var elapsed: float = rail.service.elapsed
		var throttle_at := throttle.get_global_transform_with_canvas() * Vector2(56, 14.0 + 9.0 / 11.0 * 292.0)
		_touch(9, throttle_at, true)
		var brake: Button = rail.hud.get_node("RailDeck/Brake")
		_touch(10, brake.get_global_transform_with_canvas() * (brake.size * 0.5), true)
		if notification == -1:
			rail._pause()
		elif notification == -2:
			rail._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			rail._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		else:
			rail._notification(notification)
		rail._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		rail._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		await _frames(30)
		_check(rail.paused and rail.drive_notch == -1 and rail.speed_mps == speed and rail.service.elapsed == elapsed and rail.network.pose_at().origin.distance_to(before.origin) < 0.0001, "Each pause and background route freezes a moving train until Resume", {"notification": notification})
		_check(not Input.is_action_pressed("brake") and not rail.hud._throttle_captured, "Pausing releases throttle capture and the second brake finger", {"notification":notification})
		rail.set_paused(false)
		_drag(9, throttle.get_global_transform_with_canvas() * Vector2(56, 14))
		_check(rail.drive_notch == -1, "An old drag cannot change notch after Resume")

	rail._restart()
	await _verify_passenger_loop(rail)
	await _verify_kiln_service(rail)
	await _verify_northern_service(rail)


func _verify_passenger_loop(rail: Node) -> void:
	_check(rail.service.onboard.is_empty() and rail.service.fare_total == 0, "New operation begins empty with zero fares")
	for station in rail.network.stations:
		_check(rail.service.waiting_at(station.id).size() == 3, "Each platform begins with three passengers", {"station":station.id})
	await _verify_station_boundaries(rail)
	rail._restart()
	rail._toggle_doors()
	await _verify_service_pause(rail)
	await _frames(90)
	_check(rail.service.onboard.size() == 3 and rail.drive_notch == 0, "Alder boards the initial three passengers through the actual door")
	rail.set_drive_notch(8)
	_check(rail.drive_notch == 0 and rail.speed_mps == 0.0, "Open doors interlock traction")
	rail._toggle_doors()
	var totals := [2, 5, 9]
	var station_ids := ["orchard", "east", "alder"]
	for index in station_ids.size():
		await _drive_to_station(rail, station_ids[index])
		rail._toggle_doors()
		if station_ids[index] == "alder":
			for passenger in rail.service.onboard:
				if passenger.destination_id == "alder":
					_check(passenger.deadline_at > rail.service.opened_at, "Orchard to Alder passenger has patience remaining at door open", {"remaining_seconds": passenger.deadline_at - rail.service.opened_at})
		var initial_total: int = rail.service.fare_total
		await _frames(15)
		_check(rail.service.fare_total == initial_total, "Fares wait for completed door crossing", {"station": station_ids[index]})
		await _frames(165)
		_check(rail.service.fare_total == totals[index], "Default first round pays only completed timely arrivals", {"station":station_ids[index], "total":rail.service.fare_total})
		rail._toggle_doors()
	rail._restart()
	_check(rail.network.pose_at().origin.distance_to(rail.network.edge_frame(0, rail.network.stations[0].stop_m).origin) < 0.01 and rail.service.onboard.is_empty() and rail.service.fare_total == 0, "Restart resets operation and spawn")


func _verify_kiln_service(rail: Node) -> void:
	for timely: bool in [true, false]:
		rail._restart()
		rail._toggle_doors()
		await _frames(90)
		rail._toggle_doors()
		await _frames(1201)
		rail._toggle_doors()
		await _frames(30)
		rail._toggle_doors()
		var has_kiln := false
		for passenger in rail.service.onboard:
			has_kiln = has_kiln or passenger.destination_id == "kiln"
		_check(has_kiln, "Alder refill adds a boardable Kiln passenger")
		if timely:
			rail._throw_points()
			await _drive_to_station(rail, "kiln")
		else:
			await _drive_to_station(rail, "orchard")
			await _drive_to_station(rail, "east")
			await _frames(9001)
			_check(rail.service.onboard.size() == 4, "Expired passengers remain onboard while closed")
		rail._toggle_doors()
		await _frames(150)
		_check(rail.service.fare_total == (1 if timely else 0), "Kiln branch pays one on time and skipped branch expiry pays zero", {"timely":timely, "fare":rail.service.fare_total})
	rail._restart()


func _verify_northern_service(rail: Node) -> void:
	for backing: bool in [false, true]:
		rail._restart()
		var station_id := "reed" if backing else "quay"
		if backing:
			_key(KEY_S)
			await _frames(2)
			_key(KEY_F)
		await _drive_to_station(rail, station_id, backing)
		_key(KEY_O)
		await _frames(90)
		_check(rail.service.current_station_id == station_id and rail.service.onboard.size() == 3 and rail.reverse == backing, "The driven stop boards three passengers at the new station", {"station": station_id})
		_key(KEY_O)
		await _drive_to_station(rail, "east" if backing else "alder", backing)
		_key(KEY_O)
		await _frames(90)
		_check(rail.service.fare_total == 2, "The new station's passengers earn fares at their destinations", {"station": station_id, "fare": rail.service.fare_total})
	rail._restart()


func _verify_station_boundaries(rail: Node) -> void:
	for station in rail.network.stations:
		for offset: float in [0.0, -1.25, 1.25, -4.0, 4.0, 8.0, 8.1]:
			rail._restart()
			rail.network.set("_route", [station.edge] as Array[int])
			rail.network.set("_index", 0)
			rail.network.set("_distance", station.stop_m + offset)
			rail.reverse = station.id == "east"
			rail._sync_train()
			rail._toggle_doors()
			_check((rail.service.phase != rail.Service.Phase.CLOSED) == (offset <= 8.0), "Door boundary uses station edge and eight metre limit", {"station":station.id,"offset":offset})
			if offset <= 8.0:
				_check(rail.service.boarding_aligned == (absf(offset) <= 1.25), "Actual doorway alignment distinguishes close and four metre offsets", {"station":station.id,"offset":offset})
				if offset == 0.0:
					await _frames(90)
					_check(rail.service.onboard.size() == 3, "Each station boards its visible queue including reverse arrival", {"station":station.id,"reverse":rail.reverse})
			_check(is_equal_approx(rail.landscape.queue_mouth(station.id).y, 0.62), "Queue feet share platform top", {"station":station.id})


func _verify_service_pause(rail: Node) -> void:
	await _frames(12)
	for notification: int in [-1, Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]:
		var elapsed: float = rail.service.elapsed
		var progress: float = rail.service.transfer_progress
		var income: int = rail.service.fare_total
		if notification == -1:
			rail._pause()
		else:
			rail._notification(notification)
		rail._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		rail._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		await _frames(12)
		_check(rail.paused and rail.service.elapsed == elapsed and rail.service.transfer_progress == progress and rail.service.fare_total == income, "Pause and foreground preserve an unfinished door transfer until Resume", {"notification":notification})
		rail._pause()


func _drive_to_station(rail: Node, station_id: String, backing := false) -> void:
	var station
	for candidate in rail.network.stations:
		if candidate.id == station_id:
			station = candidate
	var cruise_notch := -3 if backing else 8
	var approach_notch := -1 if backing else 1
	var reached := false
	for frame in range(15000):
		var next: Dictionary = rail.network.next_station(backing)
		var remaining: float = next.distance_m if next.station_id == station_id else INF
		var position: Vector2 = rail.network.location_at()
		if int(position.x) == station.edge:
			remaining = position.y - station.stop_m if backing else station.stop_m - position.y
		if remaining < 0.07 and remaining >= -0.1 and int(position.x) == station.edge:
			rail.set_drive_notch(0)
			Input.action_press("brake")
			await _frames(60)
			Input.action_release("brake")
			reached = rail.speed_mps == 0.0
			break
		var stopping: float = rail.speed_mps * rail.speed_mps / (2.0 * rail.DECELERATION)
		if remaining < stopping + 0.15 and rail.speed_mps > 5.0 / 3.6:
			rail.set_drive_notch(approach_notch)
		elif remaining > stopping + 15.0:
			rail.set_drive_notch(cruise_notch)
		elif rail.drive_notch == cruise_notch:
			rail.set_drive_notch(approach_notch)
		await _frames(1)
	_check(reached, "Player notch commands drive to the next stopping marker", {"station":station_id,"speed":rail.speed_mps,"position":str(rail.network.location_at())})


func _key(code: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	event.echo = false
	root.push_input(event, true)


func _touch(finger: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _drag(finger: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = at
	root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in range(count):
		await physics_frame


func _check(condition: bool, message: String, data: Dictionary = {}) -> void:
	observations.append({"scenario": scenario, "check": message, "passed": condition, "data": data})
	if not condition:
		failures += 1
		push_error("%s: %s %s" % [scenario, message, JSON.stringify(data)])
