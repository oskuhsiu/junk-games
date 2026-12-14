extends RefCounted

const Car = preload("res://f1/car.gd")

var track
var expert: bool
var grip: float
var speeds := PackedFloat32Array()
var lanes := PackedFloat32Array()
var spacing: float


func _init(circuit, advanced: bool, traction := 1.0) -> void:
	track = circuit
	expert = advanced
	grip = traction
	var size := ceili(track.track_length / 3.0)
	spacing = track.track_length / size
	var width: float = (track.road_width - Car.WIDTH) * 0.5
	var lateral := (11.3 if expert else 8.8) * grip
	for i in size:
		var distance := i * spacing
		var curve: float = track.curvature(distance)
		var approach: float = track.curvature(distance + 45) + track.curvature(distance - 45)
		var line := clampf(80 * curve - 34 * approach, -1.0, 1.0)
		lanes.append(width * 0.29 * line)
		var radius := 1.0 / maxf(absf(curve), 0.0001)
		speeds.append(minf(Car.GEARS[8], sqrt(radius * lateral)))
	for pass_index in 2:
		for i in range(size - 1, -1, -1):
			var next := speeds[(i + 1) % size]
			speeds[i] = minf(speeds[i], sqrt(next * next + 2 * braking(next) * spacing))
		for i in size:
			var before := speeds[i - 1]
			var acceleration := acceleration_at(before)
			speeds[i] = minf(speeds[i], sqrt(before * before + 2 * acceleration * spacing))


func acceleration_at(speed: float) -> float:
	if speed < 40.0:
		return lerpf(5.1, 6.81, speed / 40.0)
	if speed < 60.0:
		return lerpf(6.81, 7.23, (speed - 40.0) / 20.0)
	if speed < 80.0:
		return lerpf(7.23, 2.34, (speed - 60.0) / 20.0)
	return lerpf(2.34, 0.0, clampf((speed - 80.0) / 13.0, 0.0, 1.0))


func braking(speed: float) -> float:
	return (9.5 + 0.0028 * speed * speed) * grip * (0.87 if expert else 0.68)


func stopping_distance(speed: float) -> float:
	return speed * speed / (2 * braking(speed * 0.6)) + speed * (0.25 if expert else 0.45)


func _sample(table: PackedFloat32Array, metres: float) -> float:
	var index := floori(metres / spacing)
	return lerpf(table[posmod(index, table.size())], table[posmod(index + 1, table.size())], metres / spacing - index)


func target_speed(distance: float) -> float:
	return _sample(speeds, distance)


func line(distance: float) -> float:
	return (_sample(lanes, distance - 15) + 2 * _sample(lanes, distance) + _sample(lanes, distance + 15)) * 0.25


func snapshot(car: Car) -> Dictionary:
	var road: Dictionary = track.surface(car.global_position, car.distance)
	return {"pose": car.global_transform, "speed": car.speed, "distance": road.distance,
		"charge": car.energy.charge if car.energy.enabled else 0.0,
		"lateral": road.lateral, "gear": car.gear, "slip": maxf(car.wheels[2].slip, car.wheels[3].slip)}


func command(state: Dictionary, lane := INF, speed_limit := INF) -> Dictionary:
	var speed: float = maxf(0.0, state.speed)
	var at: float = state.distance
	var sight := 6.5 + speed * 0.43
	var ahead: Transform3D = track.sample_transform(at + sight)
	var target := ahead.origin + ahead.basis.x * (line(at + sight) if is_inf(lane) else lane)
	var pose: Transform3D = state.pose
	var delta := target - pose.origin
	var curvature := 2.0 * delta.dot(pose.basis.x) / maxf(1.0, delta.length_squared())
	var steer := clampf(atan(curvature * Car.WHEELBASE) / Car.ANGLE, -1.0, 1.0)
	var reference := at + speed * (0.25 if expert else 0.45)
	var demand := minf(speed_limit, target_speed(reference))
	var error := demand - speed
	var throttle := clampf(error * 0.55 + 0.08, 0.0, 1.0 if expert else 0.86)
	var corner_load := absf(curvature) * speed * speed
	throttle *= clampf(1.25 - corner_load / 20.0, 0.25, 1.0)
	if state.slip > 0.13:
		throttle *= 0.4
	var brake := clampf(-error * 0.23, 0.0, (0.34 + 0.000068 * speed * speed) * grip)
	var shift := 0
	if state.gear > 0:
		if state.gear < 8 and speed > Car.GEARS[state.gear] * 0.90:
			shift = 1
		elif speed < Car.GEARS[state.gear - 1] * 0.86:
			shift = -1
	return {"steer": steer, "throttle": throttle, "brake": brake, "automatic": false,
		"shift": shift, "reverse": false, "boost": false, "wing": false}
