extends SceneTree

const Track = preload("res://f1/track.gd")
const Pace = preload("res://f1/pace.gd")
const Car = preload("res://f1/car.gd")

var track := Track.new()
var failures := 0


func _spawn(at: float, lane: float, speed: float) -> Car:
	var car := Car.new()
	root.add_child(car)
	car.track = track
	car.reset_at(track.sample_transform(at).translated_local(Vector3.RIGHT * lane), at)
	car.linear_velocity = -car.global_basis.z * speed
	for wheel in car.wheels:
		wheel.omega = speed / Car.RADIUS
	while speed > Car.GEARS[car.gear]:
		car.gear += 1
	return car


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1
