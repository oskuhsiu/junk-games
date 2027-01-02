extends "res://scripts/fleet_duty.gd"

const TITLE := "Cast the Curbs"
const SITES := [
	Vector3(60, 0, 380), Vector3(60, 0, 305),
	Vector3(-60, 0, 318), Vector3(-60, 0, 380),
]
const VARIANTS := [[0, 1], [1, 2], [2, 3], [3, 0]]
const BAY_SIZE := Vector2(12, 16)
const CART_PARK := Vector3(9.5, 0, 0)
const STREET_BAY := Vector2(4, 10)
const STREET_CART := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(4.3, 0, 3.0))
const CHUTE_OFFSET := 0.36
const POUR_SECONDS := 5.0
const ROLL_SECONDS := 0.4
const EMPTY_LEVEL := 0.19
const FULL_LEVEL := 0.49
const CONCRETE := Color("b9c4c3")
const GREEN := Color("58efab")

var _route: Array
var _bay: Node3D
var _bay_size := BAY_SIZE
var _cart_park := Transform3D(Basis.IDENTITY, CART_PARK)
var _cart: Node3D
var _surface: MeshInstance3D
var _stream: MeshInstance3D
var _sign: Label3D
var _elapsed := 0.0
var _goal := 0
var _ready_at: float:
	get:
		return POUR_SECONDS * _goal / 100
var _drum := 0.0


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(62.4, 0.76, 406))


func _street_site(stop: int) -> int:
	return stop if shift_seed % VARIANTS.size() < 2 else 1 - stop


func order_spawn() -> Transform3D:
	if district.is_empty():
		return spawn_transform()
	return roadworks_pose(_street_site(0), 20.0, 0.76)


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	_route = VARIANTS[shift_seed % VARIANTS.size()]
	if not district.is_empty():
		_bay_size = STREET_BAY
		_cart_park = STREET_CART
	_stream = BAY_PARTS.cylinder(self, Vector3.ZERO, 0.14, 1.0, CONCRETE, 10)
	_stream.hide()
	_next_form()


func _next_form() -> void:
	var index: int = _route[stage]
	_goal = 55 if index % 2 == 0 else 65
	var pose := Transform3D(Basis.IDENTITY, SITES[index]) if district.is_empty() else roadworks_pose(_street_site(stage))
	_bay = make_bay_at(pose, "%d%%" % _goal, _bay_size)
	if not district.is_empty():
		MetroMap.Guidance.add_work_direction(_bay, [3.2], LINE_COLOR)
	_sign = _bay.get_node("BaySign")
	_cart = Node3D.new()
	_bay.add_child(_cart)
	_cart.transform = _cart_park
	var width := 3.6 if _goal == 55 else 4.6
	var line := lerpf(EMPTY_LEVEL, FULL_LEVEL, _goal / 100.0)
	for side: float in [-1, 1]:
		BAY_PARTS.block(_cart, Vector3(0, 0.29, side * 0.68), Vector3(width, 0.36, 0.09), SCENERY.CORAL)
		BAY_PARTS.block(_cart, Vector3(side * width * 0.5, 0.29, 0), Vector3(0.09, 0.36, 1.45), SCENERY.CORAL)
		BAY_PARTS.block(_cart, Vector3(0, line, side * 0.68), Vector3(width, 0.06, 0.12), GREEN)
		for wheel: float in [-1, 1]:
			BAY_PARTS.cylinder(_cart, Vector3(side * width * 0.38, 0.15, wheel * 0.68), 0.15, 0.15, SCENERY.INK, 10).rotation.x = PI * 0.5
	_surface = BAY_PARTS.block(_cart, Vector3(0, EMPTY_LEVEL * 0.5, 0), Vector3(width - 0.09, 1, 1.3), CONCRETE)
	_surface.scale.y = EMPTY_LEVEL
	guide_to(_bay, "Curb mold A" if stage == 0 else "Curb mold B", "POUR")
	detail = "Slow to 15 km/h in the bay"
	play_tool("mixer_drum")


func describe_work() -> String:
	return "Molds  ·  %d/2" % work_done


func describe_quality(value: float) -> String:
	return "Auto stops  ·  %d" % roundi(value)


func _parked_for_work(car: ArcadeCar) -> bool:
	return _parking_issue(car).is_empty()


func _parking_issue(car: ArcadeCar) -> String:
	if not ready_in_bay(car, _bay, _bay_size):
		return "Slow to 15 km/h in the bay"
	if not district.is_empty() and absf(_bay.to_local(car.work_tip_world() + car.global_basis.z * CHUTE_OFFSET).x) > _bay_size.x * 0.5:
		return "Park facing the arrow"
	return ""


func vr_tool_active() -> bool:
	return park_lock and _elapsed >= _ready_at and _elapsed < POUR_SECONDS


func operate(car: ArcadeCar) -> void:
	if completed:
		return
	if park_lock:
		if _elapsed >= _ready_at and _elapsed < POUR_SECONDS:
			_stop_pour()
		return
	if not _parked_for_work(car):
		return
	park_lock = true
	_elapsed = 0.0
	action_label = ""
	objective = "Fill to the green line"
	detail = "0%%  /  %d%%" % _goal


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if completed:
		return
	_drum = fmod(_drum + delta * (0.75 if park_lock else 0.15), 1.0)
	if not park_lock:
		car.set_work_pose(0, 0, _drum)
		var issue := _parking_issue(car)
		detail = "Ready to pour" if issue.is_empty() else issue
		return
	var previous := _elapsed
	_elapsed += delta
	if previous < POUR_SECONDS and _elapsed >= POUR_SECONDS:
		quality += 1
		_stop_pour()
	var deployed := smoothstep(0, ROLL_SECONDS, minf(_elapsed, POUR_SECONDS + ROLL_SECONDS - _elapsed))
	car.set_work_pose(deployed, 0, _drum)
	var tip := car.work_tip_world()
	var goal := _bay.to_local(tip + car.global_basis.z * CHUTE_OFFSET)
	goal.y = 0
	var back := _bay.global_basis.inverse() * car.global_basis.z
	var aligned := Transform3D(Basis(Vector3.UP, atan2(back.x, back.z)), goal)
	_cart.transform = _cart_park.interpolate_with(aligned, deployed)
	if _elapsed >= POUR_SECONDS:
		if deployed == 0.0:
			park_lock = false
			work_done += 1
			stage += 1
			_bay.hide()
			completed = stage == _route.size()
			if not completed:
				_next_form()
		return
	if _elapsed < ROLL_SECONDS:
		return
	if previous < ROLL_SECONDS:
		_stream.show()
		play_tool("concrete_flow")
	var fraction := _elapsed / POUR_SECONDS
	var percent := floori(fraction * 100)
	var level := lerpf(EMPTY_LEVEL, FULL_LEVEL, fraction)
	_surface.scale.y = level
	_surface.position.y = level * 0.5
	_stream.scale.y = maxf(0.05, tip.y - _cart.global_position.y - level)
	_stream.global_position = tip - Vector3.UP * _stream.scale.y * 0.5
	_sign.global_position = _cart.global_position + Vector3.UP * 1.4
	_sign.text = "%d%%" % percent
	detail = "%d%%  /  %d%%" % [percent, _goal]
	if previous < _ready_at and _elapsed >= _ready_at:
		_sign.modulate = GREEN
		objective = "Stop the pour now"
		action_label = "STOP POUR"
		play_tool("lamp_chime")


func _stop_pour() -> void:
	_elapsed = POUR_SECONDS
	action_label = ""
	_sign.hide()
	_stream.hide()
	play_tool("dock_plate")
	objective = "Mold complete"
	detail = ""
