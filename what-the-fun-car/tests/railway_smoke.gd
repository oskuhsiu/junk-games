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
	_verify_alignment()
	_verify_turnouts()
	_verify_occupied_points()
	_verify_trailing_springs()
	_verify_long_running_routes()
	_verify_look()
	await _verify_game()
	var report := FileAccess.open("res://build/railway-smoke.json", FileAccess.WRITE)
	assert(report != null)
	report.store_string(JSON.stringify({"failures": failures, "observations": observations}, "\t"))
	report.close()
	print("%s Alder Vale Railway: %d observations, %d failures" % ["PASS" if failures == 0 else "FAIL", observations.size(), failures])
	quit(0 if failures == 0 else 1)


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
	await _verify_train_pedals(rail, spawn)
	var preserved_speed: float = rail.speed_mps
	rail.hud.pause_requested.emit()
	var paused_pose: Transform3D = rail.network.pose_at()
	_check(not Input.is_action_pressed("reverse"), "Pausing clears the captured accelerator")
	_touch(2, Vector2.ZERO, false)
	await _frames(60)
	_check(rail.paused and rail.network.pose_at().origin.distance_to(paused_pose.origin) < 0.0001, "Pause freezes route progress")
	rail.hud.pause_requested.emit()
	_check(not rail.paused and rail.reverse and is_equal_approx(rail.speed_mps, preserved_speed), "Resume preserves direction and momentum")
	var accelerator: Button = rail.hud.get_node("RailDeck/Accelerator")
	var brake: Button = rail.hud.get_node("RailDeck/Brake")
	var accel_position := accelerator.get_global_transform_with_canvas() * (accelerator.size * 0.5)
	var brake_position := brake.get_global_transform_with_canvas() * (brake.size * 0.5)
	_touch(4, brake_position, true)
	_touch(2, accel_position, true)
	await _frames(180)
	_check(rail.speed_mps < 0.1 and rail.reverse, "The brake brings a moving train to rest and overrides a forward request", {"speed_mps": rail.speed_mps})
	_touch(4, brake_position, false)
	await _frames(60)
	_check(not rail.reverse and rail.speed_mps > 1.0 and rail.hud.get_node("RailDeck/View").text == "CAB VIEW", "Releasing the brake lets the held accelerator move forward and restore the front cab", {"speed_mps": rail.speed_mps})
	_touch(2, accel_position, false)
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
	rail.hud.garage_requested.emit()
	await _frames(3)
	_check(game.railway == null and not game.running and not game.free_drive, "Garage action exits the railway to normal event selection")
	_check(Vector3i(game.course_index, game.vehicle_index, game.event_index) == selection, "Returning preserves the selected road car, course and event")
	game.hud.free_drive_requested.emit()
	await _frames(3)
	_check(game.free_drive and game.running and game.railway == null, "Existing Free Drive still enters the open car map")
	game.queue_free()
	await _frames(2)
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)


func _verify_train_pedals(rail: Node, spawn: Transform3D) -> void:
	var accelerator: Button = rail.hud.get_node("RailDeck/Accelerator")
	var points: Button = rail.hud.get_node("RailDeck/Points")
	_check(not rail.hud.has_node("RailDeck/Gear"), "The railway uses the accelerator for both directions")
	for opposite: bool in [true, false]:
		var pedal_transform := accelerator.get_global_transform_with_canvas()
		var pedal_center := accelerator.size * 0.5
		var pedal_position := pedal_transform * pedal_center
		_touch(2, pedal_position, true)
		rail.hud.set_opposite_bottom(opposite)
		var switch_position := points.get_global_transform_with_canvas() * (points.size * 0.5)
		var previous_branch: int = rail.network.upcoming(false).branch
		_touch(5, switch_position, true)
		var new_branch: int = rail.network.upcoming(false).branch
		_check(previous_branch != new_branch and Input.is_action_pressed("accelerate"), "The second finger throws the facing points while the first keeps the throttle through an edge flip", {"opposite_bottom": opposite})
		_touch(5, switch_position, false)
		_check(rail.network.upcoming(false).branch == new_branch and Input.is_action_pressed("accelerate"), "Lifting the switch finger neither throws twice nor releases the throttle", {"opposite_bottom": opposite})
		var fast_position := pedal_transform * (pedal_center + Vector2.UP * accelerator.size.y * 0.4)
		_drag(2, fast_position)
		_check(Input.is_action_pressed("accelerate_fast") and accelerator.text == "FAST", "The held gesture keeps its upright direction through a HUD edge flip", {"opposite_bottom": opposite})
		_touch(2, pedal_position, false)
		_check(not Input.is_action_pressed("accelerate") and not Input.is_action_pressed("accelerate_fast") and accelerator.text == "GO", "The accelerator releases at the original finger position after an edge flip", {"opposite_bottom": opposite})
	var pedal_transform := accelerator.get_global_transform_with_canvas()
	var pedal_center := accelerator.size * 0.5
	var pedal_position := pedal_transform * pedal_center
	_touch(2, pedal_position, true)
	await _frames(180)
	_check(rail.speed_mps > 3.0 and rail.network.pose_at().origin.distance_to(spawn.origin) > 4.0, "Holding the accelerator moves the train along the rails", {"speed_mps": rail.speed_mps})
	await _frames(800)
	_check(is_equal_approx(rail.speed_mps, 21.0), "Holding GO reaches normal line speed", {"speed_kph": rail.speed_mps * 3.6})
	_drag(2, pedal_transform * (pedal_center + Vector2.UP * accelerator.size.y * 0.4))
	await _frames(420)
	_check(is_equal_approx(rail.speed_mps, 28.0) and accelerator.text == "FAST", "Dragging up reaches the fast line speed", {"speed_kph": rail.speed_mps * 3.6})
	_drag(2, pedal_transform * (pedal_center + Vector2.UP * accelerator.size.y * 0.8))
	await _frames(420)
	_check(is_equal_approx(rail.speed_mps, 35.0) and accelerator.text == "MAX", "Dragging farther up reaches the maximum line speed", {"speed_kph": rail.speed_mps * 3.6})
	rail.hud.view_requested.emit()
	_check(rail.cab_view and rail.hud.get_node("RailDeck/View").text == "CAB VIEW", "Forward cab view is active before reversing")
	_drag(2, pedal_transform * (pedal_center + Vector2.DOWN * accelerator.size.y * 0.4))
	await _frames(30)
	_check(not rail.reverse and rail.speed_mps < 34.0 and rail.speed_mps > 30.0 and accelerator.text == "REVERSE", "A down drag slows the moving train while it still travels forward", {"speed_kph": rail.speed_mps * 3.6})
	for frame in range(480):
		if rail.reverse:
			break
		await _frames(1)
	_check(rail.reverse and is_zero_approx(rail.speed_mps), "The held down drag changes direction at rest", {"speed_mps": rail.speed_mps})
	var coach_view: Transform3D = rail.stock.coach.global_transform
	var camera_to_observation: float = rail.camera.position.distance_to(coach_view * rail.stock.OBSERVATION_EYE)
	var camera_alignment: float = (-rail.camera.global_basis.z).dot(coach_view.basis.z)
	_check(rail.cab_view and rail.hud.get_node("RailDeck/View").text == "OBSERVATION" and camera_to_observation < 0.001 and camera_alignment > 0.99, "Reversing in the cab presents the rear observation view", {"eye_error_m": camera_to_observation, "alignment": camera_alignment})
	var before_reverse: Transform3D = rail.network.pose_at()
	await _frames(120)
	var reverse_pose: Transform3D = rail.network.pose_at()
	var reverse_distance := (reverse_pose.origin - before_reverse.origin).dot(before_reverse.basis.z)
	_check(reverse_distance > 2.0, "Reverse moves physically backward along the track", {"backward_m": reverse_distance})
	await _frames(380)
	_check(is_equal_approx(rail.speed_mps, 12.0), "Holding the down drag reaches reverse line speed", {"speed_kph": rail.speed_mps * 3.6})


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
