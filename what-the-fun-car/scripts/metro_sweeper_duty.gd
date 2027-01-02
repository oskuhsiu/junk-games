extends "res://scripts/fleet_duty.gd"

const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Worksite = preload("res://scripts/civic_worksite.gd")
const TITLE := "Market Cleanup"
const CURBS := [["old_market", "market_lane_t", 29.0], ["market_lane_t", "old_south_w", 35.0]]
const CURB_NAMES := ["Market Curb 1", "Market Curb 2"]
const VARIANTS := [[0], [1], [0, 1], [1, 0]]
const CURB_OFFSET := 6.15
const BRUSH_LANE_OFFSET := 0.87
const PATCHES_PER_CURB := 8
const BRUSH_RADIUS := 0.36
const LITTER_RADIUS := 0.22
const PAUSE_HALF_LENGTH := 6.6
const CROSSING_APPROACH := 24.0
const CROSSING_SIDEWALK := 8.6
const WALK_SECONDS := 8.6
const WALK_HEADWAY := 0.85
const WALK_LEAD := 0.9
const COATS := [Color("db8e59"), Color("75a582"), Color("9f7476")]
const LITTER_COLORS := [Color("f5dfad"), Color("e48959"), Color("80c3be")]
const PAUSE_COLOR := Color("ff9c74")
const CLEAR_COLOR := Color("adffe2")

var _litter: Array[Node3D] = []
var _litter_curbs := PackedInt32Array()
var _work_bays: Dictionary[int, Node3D] = {}
var _walkers: Array[Dictionary] = []
var _crossing: Node3D
var _crossing_sign: Label3D
var _pause_area: Rect2
var _crossing_elapsed := -1.0
var _paused := false
var _incident_in_area := false
var _pause_entries := 0
var _brush_down := false
var _auto_brush := false
var _cycle := 0.0
var _sidewalk := CROSSING_SIDEWALK
var _crossing_curb := 1


static func spawn_transform() -> Transform3D:
	return _street_pose(0, -13.0, CURB_OFFSET - BRUSH_LANE_OFFSET, 0.76)


func order_spawn() -> Transform3D:
	if district.is_empty():
		return spawn_transform()
	return roadworks_pose(VARIANTS[shift_seed % VARIANTS.size()][0], 16.0, 0.76, 3.7)


func _curb_name(index: int) -> String:
	return CURB_NAMES[index] if district.is_empty() else district + (" · 1" if index == 0 else " · 2")


static func _street_pose(curb: int, along: float, lateral: float, height: float) -> Transform3D:
	var stop: Array = CURBS[curb]
	var edge := Roads.edge_between(stop[0], stop[1])
	var sample := Roads.sample_edge(edge, stop[2] + along)
	var point: Vector2 = sample.pos + sample.right * lateral
	var direction: Vector2 = sample.dir
	return Transform3D(Basis.looking_at(Vector3(direction.x, 0, direction.y)), Vector3(point.x, height, point.y))


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	metric_seconds = true
	var site := Worksite.new()
	var assignments: Array = VARIANTS[shift_seed % VARIANTS.size()]
	if not district.is_empty():
		assignments = [assignments[0], 1 - assignments[0]]
		_crossing_curb = assignments[1]
		var edge := Roads.edge_by_id(City.CityLayout.WORK_STREETS[district].edge)
		_sidewalk = 8.3 if district == "North Heights" else edge.width * 0.5 + 1.6
	for index: int in assignments:
		var pose := _street_pose(index, 0, CURB_OFFSET, 0.015) if district.is_empty() else roadworks_pose(index, 0.0, 0.015, 1.15)
		var bay := make_bay_at(pose, AppLocale.t(_curb_name(index)), Vector2(1.02, 12.2))
		var direction := City.Guidance.add_work_direction(bay, [7.4, 3.8, -3.8], LINE_COLOR)
		direction.position.x = -BRUSH_LANE_OFFSET
		direction.scale.x = 0.55
		_work_bays[index] = bay
		for step in PATCHES_PER_CURB:
			var z := 5.25 - step * 1.5
			var patch := site.group(bay, Vector3(sin(step * 2.4) * 0.09, 0.071, z))
			var color: Color = LITTER_COLORS[step % LITTER_COLORS.size()]
			var cup := BAY_PARTS.cylinder(patch, Vector3.ZERO, LITTER_RADIUS, 0.11, color, 10)
			cup.rotation.y = step * 0.8
			BAY_PARTS.cylinder(patch, Vector3(0, 0.055, 0), LITTER_RADIUS * 0.88, 0.015, color.lightened(0.32), 10)
			_litter.append(patch)
			_litter_curbs.append(index)
	_setup_crossing(track as City)
	_show_next_patch()
	detail = "Line up the right brush"


func _setup_crossing(city: City) -> void:
	_crossing = Node3D.new()
	add_child(_crossing)
	var half := 7.0
	if district.is_empty():
		_crossing.global_transform = _street_pose(1, 0, 0, 0.01)
	else:
		half = Roads.edge_by_id(City.CityLayout.WORK_STREETS[district].edge).width * 0.5
		_crossing.global_transform = roadworks_pose(_crossing_curb, 0, 0.01, half)
		city.actors.reserve_crash_site(_crossing)
		BAY_PARTS.block(_crossing, Vector3(half * 0.5, 0.04, 11.0), Vector3(half - 0.4, 0.025, 0.35), PAUSE_COLOR)
	var bounds := _crossing.global_transform * AABB(Vector3(-half, 0, -PAUSE_HALF_LENGTH), Vector3(half * 2.0, 0.2, PAUSE_HALF_LENGTH * 2.0))
	_pause_area = Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
	for stripe in 9:
		BAY_PARTS.block(_crossing, Vector3((stripe - 4) * (half - 1.28) * 0.25, 0.025, 0), Vector3(0.72, 0.025, 3.2), Color("dcd1b8"))
	_crossing_sign = Label3D.new()
	_crossing_sign.position = Vector3(_sidewalk, 2.35, 2.6)
	_crossing_sign.font = AppLocale.body_font()
	_crossing_sign.pixel_size = 0.019
	_crossing_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_crossing_sign.outline_modulate = Color("163842")
	_crossing_sign.hide()
	_crossing.add_child(_crossing_sign)
	var pants := BAY_PARTS.material(Color("383e47"))
	var skin := BAY_PARTS.material(Color("bb886e"))
	var hair := BAY_PARTS.material(Color("493735"))
	for i in COATS.size():
		_walkers.append(city.actors.make_pedestrian_figure(_crossing, "MarketWalker%d" % (i + 1), pants, BAY_PARTS.material(COATS[i]), skin, hair))
	_pose_walkers()


func vr_auto_work(_car: ArcadeCar) -> void:
	_auto_brush = true


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	var local := _crossing.to_local(car.global_position)
	var crossing_end := WALK_LEAD + WALK_SECONDS + (_walkers.size() - 1) * WALK_HEADWAY
	var approaching := absf(local.z) <= CROSSING_APPROACH and absf(local.x) <= _sidewalk and absf(local.y) < City.CityActors.LAYER_CLEARANCE
	if _crossing_elapsed < 0.0 and approaching and (district.is_empty() or stage == _crossing_curb):
		_crossing_elapsed = 0.0
		_paused = true
		_crossing_sign.text = AppLocale.t("PAUSE WORK")
		_crossing_sign.modulate = PAUSE_COLOR
		_crossing_sign.show()
		_update_work_directions()
	if _paused:
		_crossing_elapsed = minf(_crossing_elapsed + delta, crossing_end)
		_pose_walkers()
		if _crossing_elapsed >= crossing_end:
			_paused = false
			_crossing_sign.text = AppLocale.t("Crossing clear").to_upper()
			_crossing_sign.modulate = CLEAR_COLOR
			_update_work_directions()
	var tip := car.work_tip_world()
	var strip := -1
	var brush: Vector3
	for curb: int in _work_bays:
		brush = _work_bays[curb].to_local(tip)
		if car.grounded and absf(brush.y) < City.CityActors.LAYER_CLEARANCE and absf(brush.z) <= 7.5 and absf(brush.x) <= WORK_TOLERANCE:
			strip = curb
			break
	if _auto_brush:
		_auto_brush = false
		if _brush_down != (not _paused and strip == stage):
			operate(car)
	var brush_area := Rect2(Vector2(tip.x, tip.z) - Vector2.ONE * BRUSH_RADIUS, Vector2.ONE * BRUSH_RADIUS * 2.0)
	var in_pause_area := _paused and car.grounded and (_pause_area.intersects(car.road_footprint()) or _pause_area.intersects(brush_area))
	if not in_pause_area:
		_incident_in_area = false
	if _paused:
		detail = "Pedestrians crossing · Raise brush and wait" if _brush_down else "Pedestrians crossing · Wait here"
	elif strip == stage:
		detail = "Brush on line" if _brush_down else "Lower the brush now"
		if _crossing_elapsed >= 0.0 and stage == _crossing_curb and not _brush_down:
			detail = "Crossing clear · Lower the brush now"
	elif strip >= 0 and _brush_down:
		detail = "RAISE BRUSH"
	elif _crossing_elapsed >= 0.0 and stage == _crossing_curb:
		detail = "Crossing clear · Sweep the remaining litter"
	else:
		detail = "Line up the right brush"
	if not _brush_down:
		return
	_cycle = fposmod(_cycle + delta * 1.8, 1.0)
	car.set_work_pose(1.0, 0, _cycle)
	if in_pause_area:
		if not _incident_in_area:
			_incident_in_area = true
			_pause_entries += 1
		detail = "Pause entry counted · Raise brush"
		quality += delta
		return
	if strip < 0 or (strip == _crossing_curb and _crossing_elapsed < 0.0):
		quality += delta
		if not _paused:
			detail = "Bring the right brush onto the litter"
		return
	var cleaned := false
	for index in _litter.size():
		var patch := _litter[index]
		if _litter_curbs[index] != strip or not patch.visible:
			continue
		if _paused and _pause_area.has_point(Vector2(patch.global_position.x, patch.global_position.z)):
			continue
		if absf(brush.z - patch.position.z) > WORK_TOLERANCE:
			continue
		patch.hide()
		work_done += 1
		cleaned = true
	if cleaned:
		_show_next_patch()
		if completed:
			car.set_work_pose(0)


func operate(car: ArcadeCar) -> void:
	_brush_down = not _brush_down
	car.set_work_pose(float(_brush_down), 0, _cycle)
	action_label = "RAISE BRUSH" if _brush_down else "LOWER BRUSH"
	if _brush_down:
		play_tool("curb_brush")
	else:
		stop_tool()


func register_impact(_impact: float) -> void:
	pass


func describe_work() -> String:
	var result := AppLocale.t("%d/%d cleaned") % [work_done, _litter.size()]
	if completed:
		result += " · " + AppLocale.t("Pause entries") + " · %d" % _pause_entries
	return result


func describe_quality(value: float) -> String:
	return "%s · %s" % [AppLocale.t("Empty brush"), AppLocale.t("%.1f s") % value]


func _pose_walkers() -> void:
	for i in _walkers.size():
		var walk := _walkers[i]
		var progress := clampf((_crossing_elapsed - WALK_LEAD - i * WALK_HEADWAY) / WALK_SECONDS, 0.0, 1.0)
		var stride := sin(progress * TAU * 13.0) * 0.55 if progress > 0.0 and progress < 1.0 else 0.0
		walk.node.position = Vector3(lerpf(_sidewalk, -_sidewalk, progress), 0.03, float(i - 1) * 0.8)
		walk.node.rotation.y = PI * 0.5
		walk.left_leg.rotation.x = stride
		walk.right_leg.rotation.x = -stride
		walk.left_arm.rotation.x = -stride * 0.65
		walk.right_arm.rotation.x = stride * 0.65


func _show_next_patch() -> void:
	for index in _litter.size():
		if not _litter[index].visible:
			continue
		stage = _litter_curbs[index]
		_update_work_directions()
		var caption := _curb_name(stage)
		set_target(_litter[index], caption, "RAISE BRUSH" if _brush_down else "LOWER BRUSH")
		(_track as City).set_activity_destination(Vector2(target_position.x, target_position.z), caption, LINE_COLOR, [], Rect2(), target_position.y)
		return
	stage = CURBS.size()
	_update_work_directions()
	completed = true
	_brush_down = false
	action_label = ""
	stop_tool()


func _update_work_directions() -> void:
	for curb: int in _work_bays:
		_work_bays[curb].get_node("WorkDirection").visible = curb == stage and (curb != _crossing_curb or not _paused)
