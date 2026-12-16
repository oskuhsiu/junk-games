extends SceneTree

const Rescue = preload("res://scripts/metro_crane_tow_duty.gd")
const City = preload("res://scripts/metro_city.gd")
const DT := 1.0 / 60.0

var city := City.new()
var car := ArcadeCar.new()
var duty: Rescue
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(city)
	car.vehicle_index = ArcadeCar.VEHICLE_BODYWORK.Kind.MOBILE_CRANE
	root.add_child(car)
	var stowed := car._fleet_bodywork.body.to_local(car.work_tip_world())
	for seed_value in range(Rescue.VARIANTS.size() + 1):
		duty = Rescue.new()
		duty.shift_seed = seed_value % Rescue.VARIANTS.size()
		city.add_child(duty)
		duty.setup("mobile_crane", city)
		await _recover(seed_value)
		var coupe := duty._coupe
		duty.queue_free()
		await process_frame
		await process_frame
		_check(not is_instance_valid(coupe) and car._fleet_bodywork.body.to_local(car.work_tip_world()).distance_to(stowed) < 0.01,
			"Abort or completion clears the coupe and stows the hook")
	car.queue_free()
	city.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Metro crane tow duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _recover(seed_value: int) -> void:
	var coupe := duty._coupe
	var roadside := coupe.global_transform
	var pickup := duty._pickup.global_transform.translated(Vector3.UP * 0.76)
	if seed_value == 0:
		await _park(Rescue.spawn_transform())
		duty.operate(car)
		_check(not duty.locked and duty.stage == 0 and coupe.global_transform == roadside, "The crane cannot lift from spawn")
		_check(await _drive([Vector2(car.position.x, car.position.z), city.nav_target_pos], -1.0), "Reverse to the disabled coupe from the actual start")
	else:
		pickup.basis = pickup.basis.rotated(Vector3.UP, 0.25)
		await _park(pickup.translated_local(Vector3(0.85, 0, -0.8)))
	_check(city.nav_target_name == "Disabled coupe" and duty.detail == "Hook aligned" and coupe.is_visible_in_tree(),
		"Seed %d has a reachable pickup with a visible coupe at %s (%s)" % [seed_value, car.global_position, duty.detail])
	duty.operate(car)
	if not _check(duty.locked and duty.action_label.is_empty(), "Lift locks the crane"):
		return
	duty.advance(1.55, car, 0.0)
	duty.operate(car)
	_check(duty.locked and duty.stage == 0 and coupe.global_position.y > roadside.origin.y + 0.25
		and _attached() and duty._sling.is_visible_in_tree(), "The hook holds the same rising car through repeated input")
	duty.advance(1.2, car, 0.0)
	var station := duty._station
	var center := duty._unload_bay.get_center()
	city.step_navigation(car.global_position, -car.global_basis.z, DT)
	_check(not duty.locked and duty.stage == 1 and duty.drive_factor < 1.0 and _attached()
		and city.nav_target_name == station.name and city.guidance._path.size() > 1 and city.guidance._path[-1] == center,
		"Loaded crane routes to " + station.name)
	duty.operate(car)
	_check(not duty.locked and not duty.completed and _attached(), "Roadside unloading leaves the coupe attached")
	if seed_value == Rescue.VARIANTS.size():
		return
	var aligned := duty._bay.global_transform.translated(Vector3.UP * 0.63)
	if seed_value == 0:
		_check(await _drive([Vector2(car.position.x, car.position.z), Vector2(-66, 409), Vector2(-64, 419), Vector2(-60, 428),
			Vector2(-55, 432.5), Vector2(-48, 434.5), Vector2(-12, 434.5), Vector2(-7, 435.5),
			Vector2(-3, 438.5), Vector2(-0.7, 442.5), Vector2(0, 447.5), center], 1.0),
			"Drive over two roads into the repair bay with the hook and coupe connected")
	else:
		var blocked := Transform3D(Basis.IDENTITY, Vector3(center.x, 0.76, duty._unload_bay.end.y - 4.0))
		await _park(blocked)
		duty.operate(car)
		_check(not duty.locked and duty.detail == "Leave room behind the crane", "Avoid unloading through the station wall")
		await _park(aligned)
	_check(duty.is_in_unload_bay(car.global_position) and duty.detail == "Ready to unload the coupe" and _attached(),
		"The grounded crane can unload at %s (%s)" % [car.global_position, duty.detail])
	duty.operate(car)
	duty.advance(1.55, car, 0.0)
	_check(duty.locked and not duty.completed and coupe.global_position.y < 0.5 and _attached(), "The crane lowers the coupe before completion")
	duty.advance(1.2, car, 0.0)
	_check(duty.completed and not duty.locked and duty.work_done == 1 and duty.drive_factor == 1.0
		and coupe.is_visible_in_tree() and duty._unload_bay.has_point(Vector2(coupe.global_position.x, coupe.global_position.z))
		and is_equal_approx(coupe.global_position.y, duty._bay.global_position.y) and not duty._sling.visible,
		"One coupe delivered inside the marked bay")


func _park(pose: Transform3D) -> void:
	car.reset_to(pose)
	car.set_controls(0.0, 0.0, 1.0)
	for frame in 25:
		await process_frame
		duty.advance(DT, car, 0.0)


func _drive(points: Array[Vector2], direction: float) -> bool:
	var route := Curve2D.new()
	for point in points:
		route.add_point(point)
	var length := route.get_baked_length()
	for frame in 2400:
		var position := Vector2(car.global_position.x, car.global_position.z)
		var offset := route.get_closest_offset(position)
		var aim := route.sample_baked(minf(offset + 4.2, length), true)
		var forward := -Vector2(car.global_basis.z.x, car.global_basis.z.z) * direction
		var steering := forward.angle_to(position.direction_to(aim)) * direction * 3.1
		var speed := car.speed_kph / 3.6
		var requested := 4.0 if length - offset > 5.0 else 2.2
		var stop := length - offset < 0.55
		var throttle := clampf((requested - speed) * 0.9, 0.0, 1.0) * direction * duty.drive_factor
		car.set_controls(steering, 0.0 if stop else throttle, 1.0 if stop else 0.0)
		await process_frame
		duty.advance(DT, car, 0.0)
		if car.obstacle_contact or (duty.stage == 1 and not _attached()):
			return false
		if stop and car.grounded and car.speed_kph < 0.25:
			return true
	return false


func _attached() -> bool:
	return duty._coupe.is_visible_in_tree() and car.work_tip_world().distance_to(duty._coupe.to_global(Rescue.LIFT_EYE)) < 0.01


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL " + label)
	return condition
