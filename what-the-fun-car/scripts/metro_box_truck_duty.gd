extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Yard = preload("res://scripts/haul_yard.gd")
const CALL := ["metro_exhibition_deliveries_v1", "Exhibition Deliveries", "Load once at Harborfront. Deliver fragile artifacts, display stands and packing material in order. Avoid impacts."]
const SITES := [
	{"edge": "mid_e__harbor_gate", "distance": 86.0, "district": "Harborfront", "cargo": "Exhibition cargo"},
	{"edge": "arts_hub__liberty_e", "distance": 48.0, "district": "Arts District", "cargo": "Fragile artifacts"},
	{"edge": "core_w_n__alley_n", "distance": 30.0, "district": "Financial Core", "cargo": "Display stands"},
	{"edge": "transit_w__fin_w_n", "distance": 24.0, "district": "Transit Quarter", "cargo": "Packing material"},
]
const BAY_SIZE := Vector2(4.6, 9.0)
const PARK_TOLERANCE := Vector2(0.62, 1.35)
const PARK_SPEED := 1.0 / 3.6
const PARK_ALIGNMENT := cos(deg_to_rad(10.0))
const FEEDBACK_SECONDS := 2.2

var _bays: Array[Node3D] = []
var _cargo: Array[Node3D] = []
var _signs: Array[Label3D] = []
var _feedback_remaining := 0.0


static func spawn_transform() -> Transform3D:
	return _bay_pose(SITES[0]).translated_local(Vector3(0.0, 0.74, 14.0))


static func _bay_pose(site: Dictionary) -> Transform3D:
	var edge := Roads.edge_by_id(site.edge)
	var sample := Roads.sample_edge(edge, site.distance)
	var forward: Vector2 = -sample.dir
	var center: Vector2 = sample.pos + Roads.right_of(forward) * (edge.width * 0.5 - 2.5)
	return Transform3D(Basis.looking_at(Vector3(forward.x, 0.0, forward.y)), Vector3(center.x, 0.02, center.y))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	for index in SITES.size():
		var bay := make_bay_at(_bay_pose(SITES[index]), "", BAY_SIZE)
		_bays.append(bay)
		Yard.dock(bay, index - 1)
		var sign := Label3D.new()
		sign.text = AppLocale.t(SITES[index].cargo)
		sign.font = AppLocale.body_font()
		sign.font_size = 48
		sign.pixel_size = 0.009
		sign.modulate = LINE_COLOR if index == 0 else Yard.COLORS[index - 1]
		sign.outline_modulate = Yard.INK
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.position = Vector3(3.7, 3.3, 0.95)
		bay.add_child(sign)
		_signs.append(sign)
	for index in range(SITES.size() - 1):
		_cargo.append(Yard.parcel(_bays[0], Vector3(3.6, 0.8, (index - 1) * 1.55), index))
	_show_stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for index in _signs.size():
			_signs[index].text = AppLocale.t(SITES[index].cargo)


func describe_work() -> String:
	return "Delivered  ·  %d/%d" % [work_done, _cargo.size()]


func describe_quality(value: float) -> String:
	return "No cargo damage" if value == 0.0 else "Cargo damage  ·  %d" % roundi(value)


func advance(delta: float, _car: ArcadeCar, _brake_input: float) -> void:
	if not completed and _feedback_remaining > 0.0:
		_feedback_remaining = maxf(0.0, _feedback_remaining - delta)
		if _feedback_remaining == 0.0:
			detail = SITES[stage].district


func operate(car: ArcadeCar) -> void:
	if completed:
		return
	var bay := _bays[stage]
	var offset := bay.to_local(car.global_position)
	var parked := car.grounded and car.linear_velocity.length_squared() <= PARK_SPEED * PARK_SPEED
	var centered := absf(offset.x) <= PARK_TOLERANCE.x and absf(offset.z) <= PARK_TOLERANCE.y and absf(offset.y) <= 1.2
	var aligned := absf(car.global_basis.z.dot(bay.global_basis.z)) >= PARK_ALIGNMENT
	if not (parked and centered and aligned):
		for index in range(stage + 1, _bays.size()):
			var other_offset := _bays[index].to_local(car.global_position)
			if absf(other_offset.x) <= BAY_SIZE.x * 0.5 and absf(other_offset.z) <= BAY_SIZE.y * 0.5 and absf(other_offset.y) <= 1.2:
				_feedback("Go there first")
				return
		_feedback("Stop and align in the bay")
		return
	if stage == 0:
		for parcel: Node3D in _cargo:
			parcel.hide()
		play_tool("cargo_latch", 730, 180, 0.17, 0.55)
	else:
		var parcel := _cargo[work_done]
		parcel.reparent(bay, false)
		parcel.position = Vector3(3.6, 0.8, 0.0)
		parcel.show()
		work_done += 1
		play_tool("dock_plate", 130, 48, 0.30, 0.65)
	stage += 1
	completed = work_done == _cargo.size()
	if completed:
		action_label = ""
	else:
		_show_stop()


func register_impact(_impact: float) -> void:
	if stage > 0 and not completed:
		quality += 1.0
		_feedback("Cargo damaged")


func _feedback(message: String) -> void:
	detail = "%s · %s" % [SITES[stage].district, message]
	_feedback_remaining = FEEDBACK_SECONDS


func _show_stop() -> void:
	var site: Dictionary = SITES[stage]
	set_target(_bays[stage], site.cargo, "LOAD CARGO" if stage == 0 else "DELIVER CARGO")
	(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), site.district, LINE_COLOR if stage == 0 else Yard.COLORS[stage - 1])
	detail = site.district
	_feedback_remaining = 0.0
