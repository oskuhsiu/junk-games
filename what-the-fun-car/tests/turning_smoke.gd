extends SceneTree

const Car = preload("res://scripts/arcade_car.gd")
const VEHICLES := ["rally_pickup_v1", "comet_gt_v1", "patrol_car", "fire_engine", "ambulance"]
const DIAMETER_BANDS := [Vector2(7.3, 8.4), Vector2(6.7, 7.7), Vector2(6.0, 7.0), Vector2(10.7, 12.3), Vector2(8.4, 9.7)]

var world: Node3D
var car: ArcadeCar
var failures := 0
var measurements: Array[Dictionary] = []
var _source_sha256 := FileAccess.get_sha256("res://scripts/arcade_car.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(500.0, 0.5, 500.0)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	ground.position.y = -0.25
	ground.add_child(collider)
	world.add_child(ground)
	var cruise := OS.get_cmdline_user_args().has("--cruise")
	var vehicles: Array = [0, 3] if cruise else [0, 1, 2, 3, 4]
	for vehicle: int in vehicles:
		car = Car.new()
		car.vehicle_index = vehicle
		world.add_child(car)
		if cruise:
			measurements.append(await _measure_circle(false, 0.35, 15.0))
		else:
			for reverse: bool in [false, true]:
				for steering: float in [-1.0, 1.0]:
					measurements.append(await _measure_circle(reverse, steering, 2.7))
		car.queue_free()
		await process_frame
	if not cruise:
		for vehicle in VEHICLES.size():
			var first := vehicle * 4
			for gear in range(2):
				var left: Dictionary = measurements[first + gear * 2]
				var right: Dictionary = measurements[first + gear * 2 + 1]
				var symmetry := absf(left.diameter_m - right.diameter_m) / maxf(left.diameter_m, right.diameter_m)
				_check(symmetry < 0.03, "%s %s left/right turning diameter agrees" % [VEHICLES[vehicle], "reverse" if gear == 1 else "forward"])
	var output := "res://build/turning-smoke.json"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	var report := FileAccess.open(output, FileAccess.WRITE)
	assert(report != null)
	report.store_string(JSON.stringify({"version": ProjectSettings.get_setting("application/config/version"), "source_sha256": _source_sha256, "physics_hz": Engine.physics_ticks_per_second, "failures": failures, "measurements": measurements}, "\t"))
	report.close()
	world.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("%s turning: %d real steady-state circles, %d failures" % ["PASS" if failures == 0 else "FAIL", measurements.size(), failures])
	quit(0 if failures == 0 else 1)


func _measure_circle(reverse: bool, steering: float, target_speed: float) -> Dictionary:
	car.reverse_gear = reverse
	car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.75, 0.0)))
	for frame in range(60):
		await physics_frame
	var integral := 0.0
	var previous_yaw := atan2(car.global_basis.z.x, car.global_basis.z.z)
	var warm_rotation := 0.0
	var measured_rotation := 0.0
	var measuring := false
	var points := PackedVector2Array()
	var poses: Array[Transform3D] = []
	var speed_sum := 0.0
	var minimum_speed := INF
	var maximum_speed := 0.0
	var elapsed := 0.0
	var grounded_frames := 0
	var sample_frames := 0
	var sign_of_drive := -1.0 if reverse else 1.0
	var delta := 1.0 / float(Engine.physics_ticks_per_second)
	for frame in range(12000):
		var speed := car.linear_velocity.dot(-car.global_basis.z) * sign_of_drive
		var error := target_speed - speed
		integral = clampf(integral + error * delta * 0.30, 0.0, 1.0)
		var throttle := clampf(error * 0.7 + integral, 0.0, 1.0)
		var brake := clampf(-error * 0.4, 0.0, 1.0)
		car.set_controls(steering, throttle, brake)
		await physics_frame
		var yaw := atan2(car.global_basis.z.x, car.global_basis.z.z)
		var step := angle_difference(previous_yaw, yaw)
		previous_yaw = yaw
		if not measuring:
			warm_rotation += step
			if absf(warm_rotation) >= TAU:
				measuring = true
			continue
		measured_rotation += step
		elapsed += delta
		var actual_speed := car.linear_velocity.slide(Vector3.UP).length()
		speed_sum += actual_speed
		minimum_speed = minf(minimum_speed, actual_speed)
		maximum_speed = maxf(maximum_speed, actual_speed)
		sample_frames += 1
		if car.grounded:
			grounded_frames += 1
		if frame % 3 == 0:
			points.append(Vector2(car.global_position.x, car.global_position.z))
			poses.append(car.global_transform)
		if absf(measured_rotation) >= TAU:
			break
	car.set_controls(0.0, 0.0, 1.0)
	var caption := "%s %s %s" % [VEHICLES[car.vehicle_index], "reverse" if reverse else "forward", "right" if steering > 0.0 else "left"]
	_check(absf(measured_rotation) >= TAU and points.size() >= 60, caption + " completes a measured full circle after a warm-up full circle")
	var mean := Vector2.ZERO
	for point in points:
		mean += point
	mean /= float(points.size())
	var xx := 0.0
	var xy := 0.0
	var yy := 0.0
	var bx := 0.0
	var by := 0.0
	for point in points:
		var offset := point - mean
		xx += offset.x * offset.x
		xy += offset.x * offset.y
		yy += offset.y * offset.y
		bx += offset.x * offset.length_squared() * 0.5
		by += offset.y * offset.length_squared() * 0.5
	var determinant := xx * yy - xy * xy
	assert(determinant > 0.0)
	var center := mean + Vector2(bx * yy - by * xy, by * xx - bx * xy) / determinant
	var radius := 0.0
	for point in points:
		radius += point.distance_to(center)
	radius /= float(points.size())
	var residual := 0.0
	for point in points:
		residual += pow(point.distance_to(center) - radius, 2.0)
	var rms := sqrt(residual / float(points.size()))
	var outer_radius := 0.0
	for child in car.get_children():
		if child is CollisionShape3D:
			var bounds: AABB = child.shape.get_debug_mesh().get_aabb()
			for pose in poses:
				for corner in range(8):
					var edge: Vector3 = pose * child.transform * bounds.get_endpoint(corner)
					outer_radius = maxf(outer_radius, Vector2(edge.x, edge.z).distance_to(center))
	if target_speed < 5.0:
		_check(minimum_speed >= 2.5 and maximum_speed <= 2.8, caption + " maintains the common low-speed range")
		var band: Vector2 = DIAMETER_BANDS[car.vehicle_index]
		_check(radius * 2.0 >= band.x and radius * 2.0 <= band.y, caption + " stays inside its parking-turn diameter band")
	else:
		_check(minimum_speed >= 14.8 and maximum_speed <= 15.2, caption + " maintains the common cruise-speed range")
	_check(grounded_frames == sample_frames, caption + " stays grounded throughout measurement")
	_check(signf(measured_rotation) == signf(-steering * sign_of_drive), caption + " turns in the expected direction")
	_check(rms < 0.10, caption + " settles into a repeatable circular path")
	var result := {
		"vehicle": VEHICLES[car.vehicle_index], "reverse": reverse, "steering": steering,
		"target_speed_mps": target_speed, "mean_speed_mps": speed_sum / float(sample_frames),
		"minimum_speed_mps": minimum_speed, "maximum_speed_mps": maximum_speed,
		"diameter_m": radius * 2.0, "outer_swept_diameter_m": outer_radius * 2.0,
		"signed_diameter_m": radius * 2.0 * signf(measured_rotation),
		"mean_yaw_radps": measured_rotation / elapsed,
		"circle_fit_rms_m": rms, "measured_rotation_deg": rad_to_deg(measured_rotation),
		"duration_seconds": elapsed, "samples": points.size(),
		"steering_gain": car._steering_gain, "maximum_yaw": car._maximum_yaw
	}
	print("TURN %s" % JSON.stringify(result))
	return result


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
