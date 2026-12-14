extends RigidBody3D

const Energy = preload("res://f1/energy.gd")
const Tyre = preload("res://f1/tyres.gd")
const HEIGHT := 0.32
const RADIUS := 0.36
const WIDTH := 2.0
const NOSE := 2.75
const WHEELBASE := 3.5
const ANGLE := PI / 9.0
const REDLINE := 12500.0
const GEARS := [0.0, 31.0, 41.0, 51.0, 61.0, 70.0, 79.0, 88.0, 100.0]
const STEP := 1.0 / 60.0
const SUBSTEPS := 10

class Wheel:
	var tyre := Tyre.new("medium", 90.0, 0.0)
	var offset: Vector3
	var contact: Vector3
	var normal: Vector3
	var material: String
	var load := 0.0
	var omega := 0.0
	var slip := 0.0
	var slip_angle := 0.0
	var force := Vector3.ZERO

	func _init(x: float, z: float) -> void:
		offset = Vector3(x, RADIUS - HEIGHT, z)


var wheels: Array[Wheel] = [
	Wheel.new(-0.81, -WHEELBASE / 2), Wheel.new(0.81, -WHEELBASE / 2),
	Wheel.new(-0.81, WHEELBASE / 2), Wheel.new(0.81, WHEELBASE / 2)
]
var track
var distance := 0.0
var lateral := 0.0
var front_angle := 0.0
var gear := 1
var rpm := 3500.0
var engine_load := 0.0
var speed: float:
	get:
		return linear_velocity.dot(-global_basis.z)
var wing_setting := 1.0
var energy := Energy.new()
var _shift_time := 0.0


func _ready() -> void:
	mass = 800.0
	inertia = Vector3(1850, 2000, 520)
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	can_sleep = false
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(WIDTH, 0.40, NOSE * 2.0)
	collider.shape = shape
	add_child(collider)


func reset_at(ground: Transform3D, metres: float) -> void:
	global_transform = ground.translated_local(Vector3.UP * HEIGHT)
	distance = metres
	lateral = track.surface(ground.origin, distance).lateral
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	gear = 1
	rpm = 3500.0
	engine_load = 0.0
	front_angle = 0.0
	_shift_time = 0.0
	energy.wing_ready = false
	energy.boost_ready = false
	energy.recovering = false
	energy.wing_open = false
	energy.deploying = false
	for wheel in wheels:
		wheel.omega = 0.0
		wheel.slip = 0.0
		wheel.slip_angle = 0.0
		wheel.force = Vector3.ZERO
		wheel.load = 0.0
		wheel.contact = ground * Vector3(wheel.offset.x, 0, wheel.offset.z)
		wheel.normal = ground.basis.y
		wheel.material = track.surface(wheel.contact, distance).material


func fit_tyres(compound := "medium", temperature := 90.0, wear := 0.0) -> void:
	for wheel in wheels:
		wheel.tyre = Tyre.new(compound, temperature, wear)


func nose() -> Vector3:
	return global_position - global_basis.z * NOSE


func drive(input: Dictionary) -> void:
	var road: Dictionary = track.surface(global_position, distance)
	distance = road.distance
	lateral = road.lateral
	front_angle = ANGLE * input.steer
	var drive_force := _transmission(input)
	var differential := clampf((wheels[2].omega - wheels[3].omega) * 42.0, -1400.0, 1400.0)
	var velocity := speed
	var usable: bool = energy.enabled and gear > 0 and input.brake == 0.0
	energy.wing_ready = (usable and velocity > 20.0
		and absf(lateral) < track.road_width * 0.5 and absf(road.curvature) < 0.001
		and absf(track.curvature(distance + 55.0)) < 0.001)
	energy.wing_open = energy.wing_ready and input.wing
	var wing := 0.0 if energy.wing_open else wing_setting
	drive_force += energy.boost(input.boost, engine_load if usable else 0.0, velocity, STEP)
	var regen: bool = energy.enabled and velocity > 3.0 and input.throttle == 0.0 and energy.charge < 1.0
	var drag := (0.56 + wing * 0.20) * absf(velocity) * velocity
	apply_central_force(global_basis.z * drag)
	var down := -global_basis.y * (0.8 + wing * 0.65) * velocity * velocity
	apply_force(down * 0.46, -global_basis.z * WHEELBASE / 2)
	apply_force(down * 0.54, global_basis.z * WHEELBASE / 2)
	var parked: bool = linear_velocity.length_squared() < 0.09 and input.throttle <= input.brake
	var braking_power := 0.0
	for index in wheels.size():
		var front := index < 2
		var thrust := 0.0 if front else drive_force * 0.5 + (-differential if index == 2 else differential)
		var brake_force: float = input.brake * 23000.0 * (0.315 if front else 0.185)
		if regen and not front:
			brake_force = maxf(brake_force, 280.0)
		var wheel := wheels[index]
		_contact(wheel, front, thrust, brake_force, parked)
		if regen and not front and wheel.load > 0.0:
			var resisting := clampf(wheel.force.dot(global_basis.z), 0.0, brake_force)
			braking_power += resisting * maxf(0.0, wheel.omega) * RADIUS
	energy.recovering = braking_power > 0.0
	if regen:
		energy.recover(braking_power, STEP)
	if parked and wheels.all(func(wheel: Wheel) -> bool: return wheel.load > 0.0):
		linear_velocity = Vector3.UP * linear_velocity.y
		angular_velocity.y = 0.0


func _transmission(input: Dictionary) -> float:
	var road_speed := absf(speed)
	_shift_time = maxf(0.0, _shift_time - STEP)
	var driven_speed := (wheels[2].omega + wheels[3].omega) * 0.5 * RADIUS
	if input.reverse and linear_velocity.length() < 0.4:
		gear = 1 if gear < 0 else -1
		_shift_time = 0.0
	if gear > 0 and _shift_time == 0.0:
		var request: int = input.shift
		if input.automatic and request == 0:
			if road_speed > GEARS[gear] * 0.90:
				request = 1
			elif road_speed < GEARS[gear - 1] * 0.86:
				request = -1
		var target := clampi(gear + request, 1, 8)
		if target != gear and maxf(road_speed, absf(driven_speed)) < GEARS[target]:
			gear = target
			_shift_time = 0.075
	var limit: float = GEARS[gear] if gear > 0 else 12.0
	var shaft := driven_speed * signf(gear)
	var clutch := clampf(shaft / 12.0, 0.0, 1.0)
	rpm = clampf(lerpf(3500.0 + 4200.0 * input.throttle, shaft / limit * REDLINE, clutch), 3500.0, REDLINE)
	engine_load = input.throttle * (0.15 if _shift_time > 0.0 else 1.0)
	if shaft >= limit:
		engine_load = 0.0
	var torque := 520.0 * (1.0 - 0.25 * pow((rpm - 10000.0) / 7000.0, 2))
	var ratio := REDLINE * TAU / (60.0 * limit)
	var capacity := lerpf(4800.0, 5450.0, clutch) + 0.93 * road_speed * road_speed
	return signf(gear) * engine_load * minf(capacity, torque * ratio)


func _contact(wheel: Wheel, front: bool, drive_force: float, brake: float, parked: bool) -> void:
	var hub := global_transform * wheel.offset
	var surface: Dictionary = track.surface(hub, distance)
	wheel.normal = surface.normal
	wheel.material = surface.material
	wheel.contact = Vector3(hub.x, surface.height, hub.z)
	var arm := wheel.contact - global_position
	var velocity := linear_velocity + angular_velocity.cross(arm)
	var compression: float = RADIUS + 0.022 - (hub.y - surface.height)
	wheel.load = 0.0
	if compression > 0.0:
		wheel.load = maxf(0.0, compression * 89090.91 - velocity.dot(wheel.normal) * 5300.0)
	var forward := -global_basis.z
	if front:
		forward = forward.rotated(global_basis.y, -front_angle)
	forward = forward.slide(wheel.normal).normalized()
	var right := forward.cross(wheel.normal)
	var longitudinal := velocity.dot(forward)
	var rolling := maxf(6.0, absf(longitudinal))
	wheel.slip_angle = atan2(velocity.dot(right), rolling)
	var side := -wheel.slip_angle / (0.115 if front else 0.105)
	var grip: float = wheel.load * surface.grip * wheel.tyre.grip()
	var step := STEP / SUBSTEPS
	var change := step * RADIUS / 1.25
	var total := Vector2.ZERO
	for substep in SUBSTEPS:
		wheel.slip = (wheel.omega * RADIUS - longitudinal) / rolling
		var demand := Vector2(wheel.slip / 0.105, side)
		var strain := demand.length()
		var forces := demand * (grip / maxf(1.0, strain))
		if strain > 1.0:
			forces *= 0.73 + 0.27 / strain
		forces *= Vector2(1.30, 1.65)
		total += forces
		wheel.omega = move_toward(wheel.omega + (drive_force - forces.x) * change, 0.0, brake * change)
	wheel.force = wheel.normal * wheel.load
	if parked and wheel.load > 0.0:
		wheel.omega = 0.0
	else:
		wheel.force += (forward * total.x + right * total.y) / SUBSTEPS
	var sliding := forward * (longitudinal - wheel.omega * RADIUS) + right * velocity.dot(right)
	wheel.tyre.roll(STEP, wheel.load, absf(longitudinal), absf(sliding.dot(wheel.force)))
	apply_force(wheel.force, arm)
