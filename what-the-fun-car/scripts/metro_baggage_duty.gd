extends "res://scripts/haul_duty.gd"

const TITLE := "Terminal Baggage Train"
const VARIANTS := [
	[Vector3(-56, 0.01, -394), Vector3.FORWARD],
	[Vector3(0, 0.01, -438), Vector3.RIGHT],
	[Vector3(56, 0.01, -397), Vector3.BACK],
	[Vector3(0, 0.01, -359), Vector3.LEFT],
]
const STREET_PICKUPS := {
	"West End": [["foundry_south__west_south_outer", 168, -1], ["west_market_outer__west_market_inner", 32, -1]],
	"East Shore": [["east_north_outer__east_mid_outer", 56, -1], ["east_north_outer__east_mid_outer", 152, -1]],
	"Northgate": [["north_terminal_outer__north_arts_outer", 112, 1], ["north_terminal_outer__north_arts_outer", 208, -1]],
	"Southbank": [["south_marina_outer__gardens_east", 40, -1], ["south_marina_outer__south_marina_inner", 32, 1]],
	"North Heights": [["heights_west__heights_east", 32, -1], ["heights_east__north_arts_outer", 48, 1]],
	"Foundry Row": [["foundry_north__foundry_center", 144, 1], ["foundry_north__foundry_center", 40, -1]],
	"Quayside": [["quay_north__quay_south", 32, -1], ["quay_north__quay_south", 104, 1]],
	"South Gardens": [["gardens_west__gardens_east", 32, 1], ["gardens_west__gardens_east", 104, -1]],
}
const STOPS := ["Gold luggage", "Blue luggage", "Baggage claim"]
const BAY_SIZE := Vector2(14, 20)
const PICKUP_SIZE := Vector2(6, 20)
const DRAWBAR := 1.82
const REAR_PIN := 1.14
const HITCH_LIMIT := PI / 5.0
const RELEASE_CLEARANCE := 3.0

var _starts: Array[Transform3D] = []
var _parking: Array[Transform3D] = []


static func spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(-56, 0.76, -368))


func _pickup_pose(index: int, behind := 0.0, height := 0.01) -> Transform3D:
	if district.is_empty():
		var site: Array = VARIANTS[(shift_seed + index) % VARIANTS.size()]
		var point: Vector3 = site[0] - site[1] * behind
		point.y = height
		return Transform3D(Basis.looking_at(site[1]), point)
	var row: Array = STREET_PICKUPS[district][(shift_seed + index) % 2]
	return curb_pose(row[0], row[1] - behind * row[2], row[2], 4.75, height)


func order_spawn() -> Transform3D:
	return spawn_transform() if district.is_empty() and shift_seed % VARIANTS.size() == 0 else _pickup_pose(0, 17.0, 0.76)


func _bay_size(index: int) -> Vector2:
	return PICKUP_SIZE if not district.is_empty() and index < 2 else BAY_SIZE


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	for index in STOPS.size():
		var pose: Transform3D
		if district.is_empty() or index < 2:
			pose = _pickup_pose(index)
		else:
			var terminal := facility("transit")
			pose = terminal.bay_pose.translated(Vector3.UP * 0.11)
			for side: float in [-2.5, 2.5]:
				_parking.append(terminal.pose.translated_local(terminal.anchors.claim + Vector3(side, 0.11, 1.9)))
		var bay := make_bay_at(pose, AppLocale.t(STOPS[index]), _bay_size(index))
		_bays.append(bay)
		if index < STOPS.size() - 1:
			_items.append(_cart(bay, index))
		elif district.is_empty():
			for offset: float in [-1.5, 1.5]:
				_parking.append(pose.translated_local(Vector3(6.1, 0, offset)))
			for z: float in [-5.0, 5.0]:
				BAY_PARTS.block(bay, Vector3(7.3, 1.6, z), Vector3(0.18, 3.2, 0.18), Yard.INK)
			BAY_PARTS.block(bay, Vector3(7.3, 3.25, 0), Vector3(3.5, 0.3, 10.4), Yard.TEAL)
	_guide_to_stop()


func _cart(bay: Node3D, index: int) -> Node3D:
	var cart := Yard.group(self, Vector3.ZERO)
	cart.global_transform = bay.global_transform.translated_local(Vector3(5.9 if district.is_empty() else 2.1, 0, 3.2))
	BAY_PARTS.block(cart, Vector3(0, 0.38, 0), Vector3(1.55, 0.22, 2.25), Yard.STEEL)
	BAY_PARTS.block(cart, Vector3(0, 0.42, -1.46), Vector3(0.15, 0.14, 0.72), Yard.INK)
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.73, 0.73]:
			BAY_PARTS.cylinder(cart, Vector3(x, 0.24, z), 0.24, 0.18, Yard.INK, 12).rotation.z = PI / 2
	for z: float in [-0.56, 0.48]:
		BAY_PARTS.block(cart, Vector3(0, 0.86, z), Vector3(1.24, 0.74, 0.81), Yard.COLORS[index])
		BAY_PARTS.block(cart, Vector3(0, 1.27, z), Vector3(0.4, 0.09, 0.13), Yard.INK)
		for x: float in [-0.42, 0.42]:
			BAY_PARTS.block(cart, Vector3(x, 0.86, z), Vector3(0.07, 0.76, 0.83), Yard.IVORY)
	return cart


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for index in _bays.size():
			_bays[index].get_node("BaySign").text = AppLocale.t(STOPS[index])


func _guide_to_stop() -> void:
	guide_to(_bays[stage], STOPS[stage], "COUPLE" if stage < _items.size() else "UNCOUPLE")
	detail = "Slow to 15 km/h in the bay"


func describe_work() -> String:
	return "Carts  ·  %d/%d" % [work_done, _items.size()]


func describe_quality(value: float) -> String:
	return "Rough events  ·  %d" % roundi(value)


func register_impact(impact: float) -> void:
	if work_done > 0 and not locked and impact > 4.0:
		quality += 1


func _hitch(car: ArcadeCar, index: int) -> Transform3D:
	if index > 0:
		return _items[index - 1].global_transform.translated_local(Vector3.BACK * REAR_PIN)
	return Transform3D(Basis.looking_at(-car.global_basis.z.slide(Vector3.UP)), car.work_tip_world())


func _cart_pose(hitch: Transform3D, angle := 0.0) -> Transform3D:
	var back := hitch.basis.z.slide(Vector3.UP).normalized().rotated(Vector3.UP, angle)
	var axle := hitch.origin + back * DRAWBAR
	var pose := MetroMap.Roads.road_pose(Vector2(axle.x, axle.z), Vector2(-back.x, -back.z), 0.73)
	pose.origin.y += 0.01
	return pose


func sync_cargo(car: ArcadeCar) -> void:
	for index in work_done:
		var wagon := _items[index]
		var hitch := _hitch(car, index)
		var pull := (wagon.global_position - hitch.origin).slide(Vector3.UP)
		var angle := clampf(hitch.basis.z.slide(Vector3.UP).signed_angle_to(pull, Vector3.UP), -HITCH_LIMIT, HITCH_LIMIT)
		wagon.global_transform = _cart_pose(hitch, angle)


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if completed:
		return
	if park_lock:
		super.advance(delta, car, brake_input)
		return
	sync_cargo(car)
	if _parked_for_work(car):
		detail = "Ready to couple" if stage < _items.size() else "Ready to uncouple"
	elif stage == _items.size() and ready_in_bay(car, _bays[stage], BAY_SIZE):
		detail = "Stop in handover bay"
	else:
		detail = "Slow to 15 km/h in the bay"


func _parked_for_work(car: ArcadeCar) -> bool:
	if not ready_in_bay(car, _bays[stage], _bay_size(stage)):
		return false
	if stage == _items.size():
		if not district.is_empty():
			var claim := _parking[0]
			var swing_radius := car.to_local(car.work_tip_world()).z + 2.0 * DRAWBAR + REAR_PIN
			return (car.global_position - claim.origin).dot(claim.basis.z) >= swing_radius
		for slot in _parking:
			if (slot.origin - car.global_position).slide(Vector3.UP).length() < RELEASE_CLEARANCE:
				return false
	return true


func operate(car: ArcadeCar) -> void:
	if completed or locked or not _parked_for_work(car):
		return
	_starts.clear()
	for wagon in _items:
		_starts.append(wagon.global_transform)
	if stage < _items.size():
		_begin("couple", 0.85, "Coupling cart")
		play_tool("hitch_lock")
	else:
		if car.global_position.distance_squared_to(_parking[0].origin) > car.global_position.distance_squared_to(_parking[1].origin):
			_parking.reverse()
		_begin("release train", 1.1, "Unloading luggage")
		play_tool("hitch_release")


func _move_equipment(car: ArcadeCar, t: float, stroke: float) -> void:
	car.set_work_pose(stroke)
	var progress := smoothstep(0, 1, t)
	if stage < _items.size():
		var coupled := _cart_pose(_hitch(car, stage))
		_items[stage].global_transform = _starts[stage].interpolate_with(coupled, progress)
	else:
		for index in _items.size():
			var pose := _starts[index].interpolate_with(_parking[index], progress)
			var pivot := car.global_position
			pivot.y = pose.origin.y
			var start := (_starts[index].origin - pivot).slide(Vector3.UP)
			var finish := (_parking[index].origin - pivot).slide(Vector3.UP)
			var sweep := start.signed_angle_to(finish, Vector3.UP) * smoothstep(0.0, 0.65, t)
			var rollout := smoothstep(0.25 if index == 0 else 0.0, 1.0, t)
			var radius := lerpf(start.length(), finish.length(), rollout)
			pose.origin = pivot + start.normalized().rotated(Vector3.UP, sweep) * radius
			if not district.is_empty():
				var outward := _parking[index].basis.z
				pose.origin += outward * maxf(0.0, outward.dot(_parking[index].origin - pose.origin))
			_items[index].global_transform = pose


func _finish_operation(_car: ArcadeCar) -> void:
	if stage < _items.size():
		_bays[stage].hide()
		work_done += 1
		drive_factor = 1.0 - 0.12 * work_done
	stage += 1
	completed = stage == STOPS.size()
	if not completed:
		_guide_to_stop()
