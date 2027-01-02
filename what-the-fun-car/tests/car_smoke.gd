extends SceneTree

const Car = preload("res://scripts/arcade_car.gd")

var car: RigidBody3D
var impact_speed: float = 0.0
var impact_normal := Vector3.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(1200.0, 0.5, 1200.0)
	var ground_collision := CollisionShape3D.new()
	ground_collision.shape = ground_shape
	ground.position.y = -0.25
	ground.add_child(ground_collision)
	world.add_child(ground)
	car = Car.new()
	car.set_paint(Color("33ccff"))
	world.add_child(car)
	assert(car.get_node("Model/body").material_override.get_shader_parameter("paint_color") == Color("33ccff"), "Paint can be selected before tree entry")
	car.set_paint(Color("ff6688"))
	assert(car.get_node("Model/body").material_override.get_shader_parameter("paint_color") == Color("ff6688"), "Paint changes update the body material")
	car.collision_event.connect(_on_collision)
	car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.75, 0.0)))
	await _frames(90)
	assert(car.grounded, "Car must rest on the road")
	assert(absf(car.position.y - 0.675) < 0.08, "Car rests at the collision half height")
	car.set_controls(0.0, 1.0, 0.0)
	await _frames(240)
	var acceleration_speed: float = car.speed_kph
	assert(acceleration_speed > 90.0 and acceleration_speed < 135.0, "Acceleration must be arcade responsive")
	await _frames(660)
	var maximum_speed: float = car.speed_kph
	assert(maximum_speed > 135.0 and maximum_speed < 151.0, "Top speed must be near 144 km/h")
	car.set_controls(0.0, 1.0, 1.0)
	await _frames(240)
	assert(car.speed_kph < 0.5, "Brake must stop the car while throttle is held")
	car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.75, 0.0)))
	await _frames(60)
	car.set_controls(0.0, 1.0, 0.0)
	await _frames(150)
	car.set_controls(0.75, 0.0, 0.28)
	await _frames(12)
	car.set_controls(0.5, 1.0, 0.0)
	await _frames(42)
	var drift_angle: float = absf(car.slip_angle)
	var drift_amount: float = car.drift_strength
	assert(car.position.x > 1.0, "Positive steering must turn driver right")
	assert(drift_angle > 0.13 and drift_amount > 0.15, "Brake tap must create lateral slip")
	car.set_controls(-0.65, 1.0, 0.0)
	await _frames(30)
	car.set_controls(0.0, 1.0, 0.0)
	await _frames(120)
	assert(absf(car.slip_angle) < drift_angle * 0.5, "Counter-steer and throttle must recover grip")
	var wall := StaticBody3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(16.0, 4.0, 1.0)
	var wall_collision := CollisionShape3D.new()
	wall_collision.shape = wall_shape
	wall.position = Vector3(0.0, 2.0, -18.0)
	wall.add_child(wall_collision)
	world.add_child(wall)
	car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.75, 0.0)))
	await _frames(60)
	impact_speed = 0.0
	car.linear_velocity = Vector3(0.0, 0.0, -20.0)
	await _frames(120)
	assert(impact_speed > 12.0, "Wall collision must report relative closing speed")
	assert(impact_normal.z > 0.8, "Impact normal must point outward from the wall")
	assert(car.position.z > -16.0, "Physical collision must prevent crossing the wall")
	wall.position = Vector3(-18.0, 2.0, 0.0)
	wall.rotation.y = PI * 0.5
	car.reset_to(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 0.75, 0.0)))
	await _frames(60)
	impact_speed = 0.0
	car.linear_velocity = Vector3(-20.0, 0.0, 0.0)
	await _frames(120)
	assert(impact_speed > 12.0 and impact_normal.x > 0.8, "Rotated collisions must report world-space outward normal")
	car.reset_to(Transform3D(Basis.IDENTITY, Vector3(8.0, 0.75, 8.0)))
	await _frames(90)
	assert(car.speed_kph < 0.5 and car.position.distance_to(Vector3(8.0, 0.675, 8.0)) < 0.15, "Reset must clear motion and controls")
	var bike := Car.new()
	bike.vehicle_index = Car.VEHICLE_BODYWORK.Kind.DELIVERY_SCOOTER
	world.add_child(bike)
	var start := Transform3D(Basis.IDENTITY, Vector3(64, 0.75, 0))
	bike.reset_to(start)
	await _frames(45)
	assert(bike.grounded and bike.flight_profile == null and bike.forward_gears == 5, "The scooter is stable on the road, has no flight profile and uses five gears")
	var front := bike.model.get_node("FrontWheel") as Node3D
	var rear := bike.model.get_node("RearWheel") as Node3D
	var front_at_rest := front.position
	var rear_at_rest := rear.position
	bike.set_controls(0.0, 1.0, 0.0, 5)
	await _frames(420)
	assert(bike.speed_kph > 95.0 and bike.speed_kph < 105.0, "Scooter top gear reaches near 100 km/h (got %.2f)" % bike.speed_kph)
	bike.reset_to(start)
	await _frames(45)
	bike.set_controls(-1.0, 1.0, 0.0)
	await _frames(30)
	var slow_lean := bike.model.basis.y.x
	assert(slow_lean < 0.0 and slow_lean > -0.12, "The scooter leans gently into a slow left turn")
	await _frames(100)
	assert(bike.position.x < start.origin.x and bike.model.basis.y.x < slow_lean - 0.2, "Left turns bank further with speed")
	assert(front.basis.x.z < -0.4 and rear.basis.x.is_equal_approx(Vector3.RIGHT), "Only the scooter front axle steers")
	bike.set_controls(1.0, 0.0, 1.0)
	await _frames(100)
	assert(bike.speed_kph < 0.5 and bike.model.basis.y.is_equal_approx(Vector3.UP), "Holding full lock at rest keeps the scooter upright")
	var seated := bike.scooter.rider.global_transform
	bike.resolve_free_drive_impact(30.0 * bike.mass, wall, Vector3.BACK)
	assert(bike.damage == 1.0 and bike.scooter.rider.global_transform.is_equal_approx(seated), "Wreck deformation affects the scooter, leaving the rider intact")
	assert(not rear.position.is_equal_approx(rear_at_rest) or not front.position.is_equal_approx(front_at_rest), "The damaged axle moves on impact")
	bike.reset_to(start)
	await _frames(45)
	assert(bike.damage == 0.0 and rear.position.is_equal_approx(rear_at_rest) and front.position.is_equal_approx(front_at_rest), "Restart restores both scooter wheels")
	bike.set_controls(1.0, 1.0, 0.0)
	await _frames(75)
	assert(bike.position.x > start.origin.x and bike.model.basis.y.x > 0.15, "The repaired scooter can accelerate and bank right")
	print("CAR_SMOKE_PASS acceleration_4s_kph=%.2f max_kph=%.2f drift_angle=%.3f drift_strength=%.3f wall_impact_mps=%.2f rest_y=%.3f" % [acceleration_speed, maximum_speed, drift_angle, drift_amount, impact_speed, car.position.y])
	quit()


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _on_collision(impact: float, direction: Vector3) -> void:
	if impact > impact_speed:
		impact_speed = impact
		impact_normal = direction
