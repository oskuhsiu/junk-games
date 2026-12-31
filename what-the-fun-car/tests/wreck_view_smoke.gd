extends SceneTree

const Layout = preload("res://scripts/port_alder_layout.gd")
const FARM_HEADING := -PI * 0.5

var game: RacingGame
var farmhouse: StaticBody3D
var panels: Dictionary[MeshInstance3D, Mesh] = {}
var wheel_positions: Dictionary[Node3D, Vector3] = {}
var wall_impact := 0.0
var camera_before_impact := Transform3D.IDENTITY
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("wreck-view-smoke")
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(2)
	for vehicle in RacingGame.VEHICLE_IDS.find("family_sedan"):
		game.hud.vehicle_requested.emit()
		await process_frame
	game.hud.free_drive_requested.emit()
	await _frames(40)
	_check(game.running and game.free_drive and RacingGame.VEHICLE_IDS[game.vehicle_index] == "family_sedan", "Garage starts Free Drive in the Family Sedan")
	var hud := game.hud
	var brake_top := hud._brake.position.y + (DrivingHud.PEDAL_TEXTURE_SIZE.y - DrivingHud.PEDAL_HIT_SIZE.y) * hud._brake.scale.y * 0.5
	_check(hud._horn_button.visible and hud._horn_button.position.x == 25.0 and hud._horn_button.get_rect().end.y < brake_top, "Horn sits above the Brake hit area on the left")
	_check(not hud._wreck_reset_button.visible, "An intact car has no Reset button")
	for building: StaticBody3D in get_nodes_in_group("port_alder_buildings"):
		if Vector2(building.position.x, building.position.z).is_equal_approx(Layout.CRASHABLE_FARMHOUSE_POINT):
			farmhouse = building
			break
	if farmhouse == null:
		push_error("Port Alder farmhouse is missing")
		quit(1)
		return
	game.car.free_drive_impact.connect(_record_impact)
	for panel: MeshInstance3D in game.car.model.find_children("*", "MeshInstance3D", true, false):
		panels[panel] = panel.mesh
	for wheel: Node3D in game.car._wheels:
		wheel_positions[wheel] = wheel.position
	await _verify_repair_bay()
	await _wreck_from_view(1, 100)
	await _wreck_from_view(0, 0)
	if await _disable_car():
		await _frames(15)
		await _restart_and_check(0, "Early restart")
	else:
		_check(false, "Hard impacts start a wreck for the early restart")
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Free Drive wreck view: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_repair_bay() -> void:
	var bay := Layout.REPAIR_BAY
	var center := bay.get_center()
	await _park(center)
	await _work_key()
	_check(game._repair_remaining == 0.0 and not game.hud._work_button.visible, "An undamaged Sedan cannot start repairs")
	var tree := get_first_node_in_group(&"free_drive_trees") as FellableTree
	if tree == null:
		_check(false, "Port Alder has an orchard tree to fell")
		return
	var tree_point := Vector2(tree.position.x, tree.position.z)
	var standing := tree.transform
	await _park(tree_point + Vector2(0.0, 7.0), 0.0)
	game.car.linear_velocity = Vector3(0.0, 0.0, -18.5)
	await _frames(65)
	var damage := game.car.damage
	var fallen := tree.transform
	_check(tree.stage == FellableTree.Stage.FALLEN and damage > 0.0 and damage < 1.0, "A real orchard collision fells the tree and causes repairable damage %.3f" % damage)
	if not (damage > 0.0 and damage < 1.0):
		await _restart_and_check(1, "Repair test setup restart")
		return
	await _park(Vector2(bay.position.x + 0.45, center.y))
	await _work_key()
	_check(game._repair_remaining == 0.0 and not game.hud._work_button.visible, "A Sedan crossing the painted edge cannot start repairs")
	await _park(center)
	Input.action_press("accelerate")
	await _frames(10)
	_check(game.car.speed_kph > 1.0 and bay.encloses(game.car.road_footprint()), "The moving repair attempt starts fully within the painted bay")
	await _work_key()
	Input.action_release("accelerate")
	_check(game._repair_remaining == 0.0 and not game.hud._work_button.visible, "A moving Sedan cannot start repairs")
	await _park(center)
	Input.action_press("accelerate_third")
	await _frames(55)
	Input.action_release("accelerate_third")
	var damaged_speed := game.car.speed_kph

	await _park(center)
	_check(game.hud._work_button.visible, "The work button offers repair when a damaged Sedan stops fully inside")
	await _work_key()
	await _frames(30)
	var repair_time := game._repair_remaining
	var repair_pose := game.car.global_transform
	var trip := game.distance_driven
	Input.action_press("accelerate")
	await _frames(25)
	_check(game.car.freeze and game.car.global_transform.is_equal_approx(repair_pose) and game.car.damage == damage, "Repair locks the parked vehicle under throttle")
	Input.action_release("accelerate")
	game.hud.pause_requested.emit()
	var paused_time := game._repair_remaining
	await _frames(40)
	_check(not game.running and game._repair_remaining == paused_time and game.car.damage == damage, "Pause freezes the repair clock and damage")
	game.hud.start_requested.emit()
	await _frames(10)
	_check(game.car.freeze and game._repair_remaining < paused_time and paused_time < repair_time, "Resume continues the same repair clock")
	game.hud._work_button.pressed.emit()
	_check(not game.car.freeze and game._repair_remaining == 0.0 and game.car.damage == damage, "The work button cancels without fixing the damage")
	Input.action_press("accelerate")
	await _frames(28)
	Input.action_release("accelerate")
	_check(game.car.speed_kph > 1.0 and game.distance_driven > trip, "Cancellation restores normal driving")

	await _park(Vector2(center.x, bay.end.y + 3.3), 0.0)
	Input.action_press("accelerate")
	for frame in 200:
		if game.car.position.z < center.y + 1.0:
			break
		await physics_frame
	Input.action_release("accelerate")
	Input.action_press("brake")
	await _frames(55)
	Input.action_release("brake")
	_check(bay.encloses(game.car.road_footprint()) and game.car.speed_kph < 1.0, "The damaged Sedan drives in from Market Square and stops fully in the repair bay")
	var parked := game.car.global_transform
	var odometer := game.distance_driven
	var model := game.car.model
	await _work_key()
	await _frames(165)
	_check(game.car.freeze and game.car.damage == damage, "The repair stays locked before three driving seconds")
	await _frames(18)
	_check(game.car.damage == 0.0 and not game.car.freeze and game.car.model == model and not game.car._engine_smoke.emitting, "Repair restores the existing model and stops engine smoke")
	_check(game.car._damage_body.scale.is_equal_approx(game.car._undamaged_scale) and game.car.global_transform.origin.distance_to(parked.origin) < 0.01 and game.car.global_basis.is_equal_approx(parked.basis), "Repair restores the body while keeping the parked pose")
	_check(is_equal_approx(game.distance_driven, odometer) and tree.stage == FellableTree.Stage.FALLEN and tree.transform.is_equal_approx(fallen), "Repair preserves the odometer and the fallen tree pose")
	await _park(center)
	Input.action_press("accelerate_third")
	await _frames(55)
	Input.action_release("accelerate_third")
	var repaired_speed := game.car.speed_kph
	print("Repair: damage %.3f -> %.3f, speed after 55 throttle ticks %.2f -> %.2f km/h, odometer retained %.1f m" % [damage, game.car.damage, damaged_speed, repaired_speed, odometer])
	_check(repaired_speed > damaged_speed * 1.05 and game.distance_driven > odometer, "The same throttle restores acceleration and adds to the ongoing trip")

	_check(await _disable_car(), "Additional real collisions fully wreck the repaired Sedan")
	await _park(center)
	await _work_key()
	_check(game.car.damage == 1.0 and game._repair_remaining == 0.0 and not game.hud._work_button.visible, "A fully wrecked Sedan cannot start repairs")
	await _restart_and_check(1, "Post-repair wreck restart")
	_check(is_zero_approx(game.distance_driven) and tree.stage == FellableTree.Stage.UPRIGHT and tree.transform.is_equal_approx(standing), "Restart resets the trip and restores the orchard tree")


func _park(point: Vector2, yaw: float = PI) -> void:
	game.car.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(point.x, game.track.ground_height(point) + 0.76, point.y))
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.sleeping = false
	game.car.reset_physics_interpolation()
	Input.action_press("brake")
	await _frames(36)
	Input.action_release("brake")


func _work_key() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.physical_keycode = KEY_F
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await process_frame


func _wreck_from_view(view: int, effects: int) -> void:
	var view_name := "cockpit" if view == 0 else "chase"
	var preferences := DrivingPreferences.new()
	preferences.values[&"effect_intensity"] = effects
	preferences.values[&"hud_size"] = 1 if view == 0 else 0
	game.hud.preferences_applied.emit(preferences)
	if game.camera_mode != view:
		game.hud.view_requested.emit()
	await _frames(2)
	_check(game.car.visible == (view == 1), "%s starts with the expected driving body visibility" % view_name)
	await _drive_into_farmhouse(18.0)
	_check(wall_impact > 15.0 * game.car.mass and game.car.damage > 0.0 and game.car.damage < 1.0 and game.car.visible == (view == 1), "%s remains in the driving view after a survivable collision" % view_name)
	if not await _disable_car():
		_check(false, "%s reaches total failure from separate real contacts" % view_name)
		await _restart_and_check(view, view_name)
		return
	var hud := game.hud
	var reset := hud._wreck_reset_button
	_check(game._wreck_elapsed < RacingGame.WRECK_PULLBACK_SECONDS and not reset.visible, "%s Reset is hidden when the pullback starts" % view_name)
	var crash_position := game.car.global_position
	var start := game.camera.global_transform
	var previous := camera_before_impact
	var largest_step := 0.0
	for frame in 25:
		var pose := game.camera.global_transform
		largest_step = maxf(largest_step, previous.origin.distance_to(pose.origin))
		previous = pose
		await physics_frame
	var middle := game.camera.global_transform
	_check(largest_step < 1.5, "%s camera starts pullback without a position jump" % view_name)
	_check(game.running and hud._best.text == "ENGINE DISABLED", "%s keeps the drive HUD with an engine failure status" % view_name)
	_check(game._wreck_elapsed < RacingGame.WRECK_PULLBACK_SECONDS and not reset.visible, "%s Reset stays hidden during pullback" % view_name)
	if view == 0:
		game.hud.pause_requested.emit()
		await _frames(25)
		_check(not game.running and game.car.damage == 1.0 and game.hud._overlay_kind == "pause", "Pause opens during the wreck view")
		_check(game.camera.global_position.distance_to(middle.origin) < 0.1, "Pause holds the in-progress camera pose")
		game.hud.start_requested.emit()
		await _frames(2)
		_check(game.running and game.car.damage == 1.0 and game.camera.global_position.distance_to(middle.origin) < 0.2, "Resume continues the pullback from the paused pose")
	await _frames(130)
	var speed_top := hud._speed_group.get_global_transform() * Vector2.ZERO
	_check(game._wreck_elapsed >= RacingGame.WRECK_PULLBACK_SECONDS and reset.is_visible_in_tree() and not hud._work_button.visible, "%s offers Reset after the pullback with no Work button" % view_name)
	_check(is_equal_approx(reset.get_rect().get_center().x, hud.size.x * 0.5) and reset.get_global_rect().end.y <= speed_top.y - 19.0, "%s Reset is centered and clears the speed readout" % view_name)
	var rest := game.car.global_transform
	var hold := game.camera.global_transform
	var deformed := 0
	for panel: MeshInstance3D in panels:
		if panel.is_visible_in_tree() and panel.mesh != panels[panel] and panel.mesh.get_faces() != panels[panel].get_faces():
			deformed += 1
	var displaced_wheels := 0
	for wheel: Node3D in wheel_positions:
		if wheel.position.distance_to(wheel_positions[wheel]) > 0.08:
			displaced_wheels += 1
	_check(game.car.is_visible_in_tree() and deformed > 0 and displaced_wheels > 0 and game.car._engine_smoke.emitting == (effects > 0), "%s shows damaged panels and displaced wheels at %d%% effects" % [view_name, effects])
	var focus := rest.origin + Vector3.UP * 0.65
	var sight := PhysicsRayQueryParameters3D.create(focus, hold.origin)
	sight.exclude = [game.car.get_rid()]
	var clear := game.get_world_3d().direct_space_state.intersect_ray(sight).is_empty()
	var exterior := (hold.origin - rest.origin).slide(Vector3.UP).normalized()
	var forward := rest.basis.z.slide(Vector3.UP).normalized()
	var side := absf(exterior.dot(forward.cross(Vector3.UP)))
	var depth := absf(exterior.dot(forward))
	_check(game.camera.is_position_in_frustum(focus) and clear and side > 0.25 and depth > 0.25 and absf(hold.basis.x.y) < 0.02, "%s keeps the wreck in a level three-quarter view with a clear sightline" % view_name)
	var right := forward.cross(Vector3.UP)
	_check(exterior.dot(right) * game.car.wreck_corner_direction.dot(right) > 0.0, "%s shows the crushed corner facing the camera" % view_name)
	_check(start.origin.distance_to(middle.origin) > 0.12 and middle.origin.distance_to(hold.origin) > 0.12 and hold.origin.distance_to(focus) > 5.0, "%s camera moves through intermediate poses to a pulled-back view" % view_name)
	var drift := rest.origin.distance_to(crash_position)
	_check(drift < 3.0 and game.car.speed_kph < 0.4 and game.car.linear_velocity.length() < 0.12, "%s car settles %.2f m from the impact" % [view_name, drift])
	Input.action_press("reverse")
	Input.action_press("steer_left")
	await _frames(120)
	Input.action_release("reverse")
	Input.action_release("steer_left")
	_check(game.car.global_transform.origin.distance_to(rest.origin) < 0.05 and game.car.global_basis.is_equal_approx(rest.basis) and game.car.damage == 1.0, "%s wreck stays in place under throttle and steering" % view_name)
	_check(game.camera.global_position.distance_to(hold.origin) < 0.05 and game.camera.global_basis.is_equal_approx(hold.basis), "%s camera holds its inspection pose" % view_name)
	print("%s wreck: largest initial step %.2f m, pullback %.2f m, distance %.2f m, settle %.2f m, side %.2f, depth %.2f, panels %d, wheels %d" % [view_name, largest_step, start.origin.distance_to(hold.origin), hold.origin.distance_to(focus), drift, side, depth, deformed, displaced_wheels])
	if view == 1:
		game.controls.update_from_gravity(Vector3(6.3, -7.5, 0.0))
		await _frames(3)
		_check(not game.hud._opposite_bottom and game.camera.global_basis.is_equal_approx(hold.basis), "Steering tilt leaves the wreck horizon level")
		var before_flip := game.camera.global_position
		game.controls.update_from_gravity(Vector3(0.0, 9.8, 0.0))
		await _frames(3)
		_check(game.hud._opposite_bottom and game.camera.global_basis.y.dot(hold.basis.y) < -0.999 and game.camera.global_position.distance_to(before_flip) < 0.01, "The opposite landscape edge flips the wreck horizon with the HUD")
		game.controls.update_from_gravity(Vector3(0.0, -9.8, 0.0))
		await _frames(3)
		_check(not game.hud._opposite_bottom and game.camera.global_basis.is_equal_approx(hold.basis), "The original landscape edge restores the wreck horizon")
	_tap(hud._top_actions.get_child(1))
	_check(hud._overlay_kind == "pause" and not reset.visible, "%s Pause hides Reset" % view_name)
	_tap(hud._resume_button)
	_check(hud._overlay_kind == "hidden" and reset.visible, "%s Resume restores Reset" % view_name)
	await _restart_and_check(view, view_name, true)


func _disable_car() -> bool:
	for approach in 6:
		await _drive_into_farmhouse(25.0)
		if game.car.damage == 1.0:
			return wall_impact > 15.0 * game.car.mass
	return false


func _drive_into_farmhouse(pace: float) -> void:
	var orientation := Basis(Vector3.UP, FARM_HEADING)
	var center := farmhouse.global_position
	game.car.global_transform = Transform3D(orientation, Vector3(center.x, 0.76, center.z) + orientation.z * 95.0)
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.sleeping = false
	game.car.reset_physics_interpolation()
	await _frames(35)
	wall_impact = 0.0
	for frame in 900:
		if game.car.speed_kph / 3.6 < pace:
			Input.action_press("accelerate_third")
		else:
			Input.action_release("accelerate_third")
		camera_before_impact = game.camera.global_transform
		await physics_frame
		if wall_impact > 0.0:
			break
	Input.action_release("accelerate_third")
	print("Farmhouse approach at %.0f m/s: wall impact %.0f, damage %.2f" % [pace, wall_impact, game.car.damage])


func _record_impact(body: PhysicsBody3D, strength: float, _normal: Vector3) -> void:
	if body == farmhouse:
		wall_impact = strength


func _restart_and_check(view: int, context: String, use_reset_button := false) -> void:
	if use_reset_button:
		_tap(game.hud._wreck_reset_button)
	else:
		game.hud.restart_requested.emit()
	await _frames(40)
	var restored := true
	for panel: MeshInstance3D in panels:
		restored = restored and panel.mesh == panels[panel]
	for wheel: Node3D in wheel_positions:
		restored = restored and wheel.position.is_equal_approx(wheel_positions[wheel])
	_check(game.running and game.car.damage == 0.0 and restored and not game.car._engine_smoke.emitting, "%s restores original panels, wheels and engine" % context)
	_check(game.camera_mode == view and game.car.visible == (view == 1) and game.car.global_position.distance_to(Layout.SPAWN) < 3.0, "%s restores the chosen driving view at spawn" % context)
	_check(not game.hud._wreck_reset_button.visible, "%s hides Reset after respawning" % context)


func _tap(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
		event.pressed = pressed
		root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
