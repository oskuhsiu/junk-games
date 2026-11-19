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


func _wreck_from_view(view: int, effects: int) -> void:
	var view_name := "cockpit" if view == 0 else "chase"
	var preferences := DrivingPreferences.new()
	preferences.values[&"effect_intensity"] = effects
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
	_check(game.running and game.hud._best.text == "ENGINE DISABLED", "%s keeps the drive HUD with an engine failure status" % view_name)
	if view == 0:
		game.hud.pause_requested.emit()
		await _frames(25)
		_check(not game.running and game.car.damage == 1.0 and game.hud._overlay_kind == "pause", "Pause opens during the wreck view")
		_check(game.camera.global_position.distance_to(middle.origin) < 0.1, "Pause holds the in-progress camera pose")
		game.hud.start_requested.emit()
		await _frames(2)
		_check(game.running and game.car.damage == 1.0 and game.camera.global_position.distance_to(middle.origin) < 0.2, "Resume continues the pullback from the paused pose")
	await _frames(130)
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
	game.hud.gear_requested.emit()
	Input.action_press("accelerate")
	Input.action_press("steer_left")
	await _frames(120)
	Input.action_release("accelerate")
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
	await _restart_and_check(view, view_name)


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
			Input.action_press("accelerate")
		else:
			Input.action_release("accelerate")
		camera_before_impact = game.camera.global_transform
		await physics_frame
		if wall_impact > 0.0:
			break
	Input.action_release("accelerate")
	print("Farmhouse approach at %.0f m/s: wall impact %.0f, damage %.2f" % [pace, wall_impact, game.car.damage])


func _record_impact(body: PhysicsBody3D, strength: float, _normal: Vector3) -> void:
	if body == farmhouse:
		wall_impact = strength


func _restart_and_check(view: int, context: String) -> void:
	game.hud.restart_requested.emit()
	await _frames(40)
	var restored := true
	for panel: MeshInstance3D in panels:
		restored = restored and panel.mesh == panels[panel]
	for wheel: Node3D in wheel_positions:
		restored = restored and wheel.position.is_equal_approx(wheel_positions[wheel])
	_check(game.running and game.car.damage == 0.0 and restored and not game.car._engine_smoke.emitting, "%s restores original panels, wheels and engine" % context)
	_check(game.camera_mode == view and game.car.visible == (view == 1) and game.car.global_position.distance_to(Layout.SPAWN) < 3.0, "%s restores the chosen driving view at spawn" % context)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
