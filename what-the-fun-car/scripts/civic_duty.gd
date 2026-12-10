extends "res://scripts/fleet_duty.gd"

const Worksite = preload("res://scripts/civic_worksite.gd")
const CALLS := {
	"street_sweeper": ["curb_cleanup_v1", "After the Parade", "Sweep both leaf trails with the right brush. Raising it between trails saves off-route brush time."],
	"snowplow": ["shuttle_lane_v1", "Open the Shuttle Lane", "Push both drifts to the blue shoulders. Lift the blade to send the shuttle. Each blocked test counts."],
	"bucket_truck": ["night_lights_v1", "Light the Night Road", "Park at each lamp and lift the bucket to its marked height. Wrong-height repairs count."],
	"road_roller": ["final_asphalt_v1", "The Final Lift", "Roll all three asphalt strips at 12 km/h or slower. Each cell crossed too fast needs rework."],
	"mobile_crane": ["harbor_lift_v1", "Unloading Day", "Deploy at the dock. Catch each crate under the hook, then drop it in its matching outline. Wrong drops count."],
	"concrete_mixer": ["grandstand_forms_v1", "Pour the Grandstand", "Back the chute over each form. Stop at its marked fill range. Spills and overfills count."]
}
const CELLS_PER_STRIP := 8
const ROLLER_LIMIT := 12.0
const CRANE_PIVOT_Z := 0.3
const CRANE_REACH := 2.7
const FORM_LIMITS := [Vector2(0.60, 0.75), Vector2(0.75, 0.90)]
const PLOW_SHIFT_SITES := [43.0, 72.0, 111.0, 143.0]
const PLOW_SHIFT_DRIFTS := [Vector2(5, -5), Vector2(6, -4), Vector2(3, -7), Vector2(7, -6)]
const ROLLER_SHIFT_SITES := [47.0, 75.0, 107.0, 141.0]
const ROLLER_SHIFT_STRIPS := [[-2.8, 0.0], [-2.8, 0.0, 2.8], [0.0, 2.8], [-2.8, 2.8]]
const MIXER_SHIFT_SITES := [[40.0, 74.0], [63.0, 101.0], [87.0, 124.0], [105.0, 151.0]]
const MIXER_SHIFT_LIMITS := [
	[Vector2(0.48, 0.65), Vector2(0.70, 0.87)],
	[Vector2(0.72, 0.87), Vector2(0.47, 0.63)],
	[Vector2(0.55, 0.76), Vector2(0.81, 0.96)],
	[Vector2(0.63, 0.80), Vector2(0.55, 0.75)],
]

var site := Worksite.new()
var _tool_down := false
var _cycle := 0.0
var _angle := 0.0
var _boom := 0.0
var _drum_release := 0.0
var _stow_legs := false
var _cell_state := PackedByteArray()
var _banked := [false, false]
var _in_contact := false
var _shuttle_running := false
var _repair_done := false
var _carried := -1
var _delivered := [false, false]
var _fill := 0.0
var _pouring := false
var _spilling := false
var _form_limits := FORM_LIMITS


func setup(vehicle_id: String, track: RacingTrack) -> void:
	super.setup(vehicle_id, track)
	match vehicle_id:
		"street_sweeper", "road_roller":
			var sweep := vehicle_id == "street_sweeper"
			if sweep:
				for i in 2:
					site.build_strip(make_bay(39.0 + i * 30, "CURB %d" % (i + 1), 4.8, Vector2(1.55, 12.6)), true)
			else:
				var route := shift_seed % ROLLER_SHIFT_SITES.size()
				var site_distance: float = 52.0 if shift_seed < 0 else ROLLER_SHIFT_SITES[route]
				var strips: Array = [-2.8, 0.0, 2.8] if shift_seed < 0 else ROLLER_SHIFT_STRIPS[route]
				for i in strips.size():
					site.build_strip(make_bay(site_distance, "STRIP %d" % (i + 1), strips[i], Vector2(2.0, 12.6)), false)
			_cell_state.resize(site.cells.size())
			metric_seconds = sweep
			metric_unit = "off-route brushing" if sweep else "speed-marked cells"
			_surface_progress()
		"snowplow":
			var route := shift_seed % PLOW_SHIFT_SITES.size()
			var site_distance: float = 54.0 if shift_seed < 0 else PLOW_SHIFT_SITES[route]
			var drifts: Vector2 = Vector2(4.0, -5.0) if shift_seed < 0 else PLOW_SHIFT_DRIFTS[route]
			site.build_snow_lane(make_bay(site_distance, "SHUTTLE LANE", 0, Vector2(5.8, 26)), drifts)
			metric_unit = "blocked shuttle tests"
			work_text = "0 / 2 drifts banked"
			set_target(site.bays[0], "Push both drifts to a blue shoulder", "LOWER PLOW")
		"bucket_truck":
			_setup_bucket_evening()
			metric_unit = "wrong-height repairs"
			work_text = "0 / 2 lamps lit"
			_setup_bucket_site()
			_show_bucket_target()
		"mobile_crane":
			site.build_cargo(make_bay(43, "HOIST BAY", 0, Vector2(2.9, 6.2)), CRANE_PIVOT_Z, CRANE_REACH)
			metric_unit = "misplaced crates"
			work_text = "0 / 2 crates landed"
			set_target(site.bays[0], "Park facing forward in the hoist bay", "DEPLOY LEGS")
		"concrete_mixer":
			var site_distances := [40.0, 74.0]
			if shift_seed >= 0:
				var route := shift_seed % MIXER_SHIFT_SITES.size()
				site_distances = MIXER_SHIFT_SITES[route]
				_form_limits = MIXER_SHIFT_LIMITS[route]
			for i in 2:
				site.build_form(make_bay(site_distances[i], "FORM %d" % (i + 1), 2.2), i, _form_limits[i])
			metric_unit = "spills / overfills"
			work_text = "0 / 2 molds poured"
			set_target(site.bays[0], "Back the chute over form 1", "POUR")


func advance(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if completed:
		return
	_cycle = fposmod(_cycle + delta * 1.8, 1.0)
	match _vehicle_id:
		"street_sweeper", "road_roller":
			_advance_surface(delta, car)
		"snowplow":
			_advance_plow(delta, car)
		"bucket_truck":
			_advance_bucket(delta, car, brake_input)
		"mobile_crane":
			_advance_crane(delta, car, brake_input)
		"concrete_mixer":
			_advance_mixer(delta, car)


func operate(car: ArcadeCar) -> void:
	if completed:
		return
	match _vehicle_id:
		"street_sweeper", "road_roller":
			_tool_down = not _tool_down
			car.set_work_pose(float(_tool_down), 0, _cycle)
			_in_contact = false
			stop_tool()
			if _tool_down and _vehicle_id == "street_sweeper":
				play_tool("curb_brush", 83, 116, 0.30, 0.86, true)
			_surface_progress()
		"snowplow":
			if _shuttle_running:
				return
			_tool_down = not _tool_down
			car.set_work_pose(float(_tool_down), 0, _cycle)
			_in_contact = false
			drive_factor = 1
			play_tool("blade_lower" if _tool_down else "blade_lift", 360 if _tool_down else 150, 105 if _tool_down else 540, 0.45)
			action_label = "LIFT / TEST" if _tool_down else ""
			if not _tool_down:
				detail = "Testing the lane"
				site.shuttle.position.z = 14
				_shuttle_running = true
		"bucket_truck":
			_operate_bucket(car)
		"mobile_crane":
			_operate_crane(car)
		"concrete_mixer":
			_operate_mixer(car)


func register_impact(_impact: float) -> void:
	pass


func _surface_progress() -> void:
	var sweep := _vehicle_id == "street_sweeper"
	work_text = "%d / %d %s" % [work_done, site.cells.size(), "patches swept" if sweep else "cells rolled"]
	var next := -1
	for i in _cell_state.size():
		if _cell_state[i] != 1:
			next = i
			break
	if next < 0:
		completed = true
		stage = site.bays.size()
		stop_tool()
		return
	stage = floori(float(next) / CELLS_PER_STRIP)
	var verb := ("RAISE BRUSH" if _tool_down else "LOWER BRUSH") if sweep else ("DRUM OFF" if _tool_down else "DRUM ON")
	set_target(site.cells[next], "Sweep the right curb · trail %d" % (stage + 1) if sweep else "Roll strip %d below 12 km/h" % (stage + 1), verb)


func _advance_surface(delta: float, car: ArcadeCar) -> void:
	if not _tool_down:
		detail = "%d m to next patch" % roundi(car.global_position.distance_to(target_position))
		return
	var sweep := _vehicle_id == "street_sweeper"
	car.set_work_pose(1.0, 0, _cycle)
	var tip := car.work_tip_world()
	var contact := false
	var new_work := false
	var rough_ground := false
	for i in site.cells.size():
		var offset := site.cells[i].to_local(tip)
		if absf(offset.x) > (0.52 if sweep else 0.88) or absf(offset.z) > 0.80:
			continue
		contact = true
		if _cell_state[i] == 1:
			continue
		rough_ground = true
		if not sweep and car.speed_kph > ROLLER_LIMIT:
			if _cell_state[i] == 0:
				quality += 1
				_cell_state[i] = 2
				site.paint_roller_cell(i, true)
		elif sweep or car.speed_kph > 0.45:
			_cell_state[i] = 1
			work_done += 1
			new_work = true
			if sweep:
				site.cells[i].hide()
			else:
				site.paint_roller_cell(i, false)
	if sweep:
		if not contact:
			quality += delta
		detail = "Brush on the leaf line" if contact else "Right brush outside the trail"
	else:
		_drum_release = 0.48 if rough_ground else maxf(0, _drum_release - delta)
		var vibrating := contact and _drum_release > 0 and car.speed_kph > 0.45
		if vibrating != _in_contact:
			if vibrating:
				play_tool("asphalt_drum", 52, 60, 0.42, 0.32, true)
			else:
				stop_tool()
		_in_contact = vibrating
		detail = "Too fast · return to the red cells" if car.speed_kph > ROLLER_LIMIT and contact else "Drum on · %d km/h" % roundi(car.speed_kph)
	if new_work:
		_surface_progress()
		if completed:
			car.set_work_pose(0)


func _advance_plow(delta: float, car: ArcadeCar) -> void:
	var bay := site.bays[0]
	if _shuttle_running:
		var next_z := site.shuttle.position.z - delta * 6.5
		for i in site.snow.size():
			var drift := site.snow[i]
			if not _banked[i] and next_z <= drift.position.z + 2.15 and site.shuttle.position.z >= drift.position.z:
				quality += 1
				_shuttle_running = false
				action_label = "LOWER PLOW"
				detail = "Shuttle blocked · push the remaining snow sideways"
				return
		site.shuttle.position.z = next_z
		if next_z <= -14:
			_shuttle_running = false
			completed = work_done == 2
			stage = 2 if completed else 0
			action_label = "" if completed else "LOWER PLOW"
			work_text = "2 drifts banked · shuttle through" if completed else work_text
			stop_tool()
		return
	if not _tool_down:
		return
	var contacting := false
	var speed := maxf(0.0, car.linear_velocity.dot(-car.global_basis.z))
	var tip := car.work_tip_world()
	for i in site.snow.size():
		if _banked[i] or speed < 0.12:
			continue
		var drift := site.snow[i]
		var offset := car.global_basis.inverse() * (drift.global_position - tip)
		if absf(offset.x) > 2.85 or absf(offset.z) > 1.20:
			continue
		contacting = true
		var push := (-car.global_basis.z + car.global_basis.x * 0.78) * minf(speed, 9.0) * delta
		drift.position += bay.global_basis.inverse() * push
		drift.position.z = clampf(drift.position.z, -10, 10)
		if absf(drift.position.x) >= 2.68:
			drift.position.x = signf(drift.position.x) * 4.3
			_banked[i] = true
			work_done += 1
			work_text = "%d / 2 drifts banked" % work_done
	if contacting != _in_contact:
		if contacting:
			play_tool("blade_scrape", 73, 96, 0.34, 0.91, true)
		else:
			stop_tool()
	_in_contact = contacting
	drive_factor = 0.47 if contacting else 1.0
	detail = "Lane clear · lift to send shuttle" if work_done == 2 else "Push forward · angled blade feeds right"


func _parked(car: ArcadeCar, bay: Node3D, radius: float, aligned := false) -> bool:
	var offset := bay.to_local(car.global_position)
	return Vector2(offset.x, offset.z).length() <= radius and car.speed_kph <= 2.0 and (not aligned or car.global_basis.z.dot(bay.global_basis.z) >= 0.94)


func _setup_bucket_evening() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		tree_exiting.connect(camera.set_environment.bind(camera.environment), CONNECT_ONE_SHOT)
		camera.environment = site.evening_environment(get_world_3d().environment)


func _setup_bucket_site() -> void:
	for i in Worksite.LAMP_HEIGHTS.size():
		var bay := make_bay(38 + 29 * i, "LAMP %d" % (i + 1), 2.2)
		site.build_lamp(bay, i)


func _show_bucket_target() -> void:
	set_target(site.bays[stage], "Park beside the first lamp" if stage == 0 else "Park beside the second lamp", "DEPLOY")


func _parked_for_bucket(car: ArcadeCar) -> bool:
	return _parked(car, site.bays[stage], 2.0)


func _bucket_target_height() -> float:
	return Worksite.LAMP_HEIGHTS[stage]


func _advance_bucket(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if not park_lock:
		detail = "Stop in lamp bay · %d m" % roundi(car.global_position.distance_to(target_position))
		return
	if _repair_done:
		return
	var previous := _boom
	_boom = clampf(_boom + (throttle_input - brake_input) * delta * 0.32, 0, 1)
	car.set_work_pose(_boom)
	var moving := not is_equal_approx(_boom, previous)
	if moving != _in_contact:
		if moving:
			play_tool("basket_motor", 176, 238, 0.43, 0.10, true)
		else:
			stop_tool()
	_in_contact = moving
	var height := car.work_tip_world().y - site.bays[stage].global_position.y
	detail = "Gas up / brake down · %.1f / %.1f m" % [height, _bucket_target_height()]


func _operate_bucket(car: ArcadeCar) -> void:
	if not park_lock:
		if not _parked_for_bucket(car):
			detail = "Stop inside the lamp bay first"
			return
		park_lock = true
		action_label = "REPAIR LAMP"
		objective = "Raise the bucket to the marked height"
		play_tool("basket_deploy", 102, 280, 0.36)
		return
	if _repair_done:
		car.set_work_pose(0)
		_boom = 0
		_repair_done = false
		park_lock = false
		stage += 1
		play_tool("basket_stow", 252, 96, 0.42)
		if stage == site.bays.size():
			completed = true
		else:
			_show_bucket_target()
		return
	var height := car.work_tip_world().y - site.bays[stage].global_position.y
	if absf(height - _bucket_target_height()) > 0.26:
		quality += 1
		detail = "Wrong height · %.1f m needed" % _bucket_target_height()
		return
	site.light_lamp(stage)
	work_done += 1
	work_text = "%d / 2 lamps lit" % work_done
	_repair_done = true
	_in_contact = false
	action_label = "STOW BUCKET"
	objective = "Stow the bucket before driving"
	detail = "Lamp restored"
	play_tool("lamp_chime", 680, 1190, 0.48, 0.025)


func _advance_crane(delta: float, car: ArcadeCar, brake_input: float) -> void:
	if not park_lock:
		detail = "Stop facing the direction of travel"
		return
	if work_done == 2:
		return
	_stow_legs = brake_input > 0.5 and _carried < 0
	action_label = "STOW SUPPORTS" if _stow_legs else ("DROP" if _carried >= 0 else "HOOK")
	if not _tool_player.playing:
		play_tool("crane_hydraulics", 114, 166, 0.50, 0.19, true)
	_angle = wrapf(_angle + delta * 0.64, -PI, PI)
	car.set_work_pose(1.0, _angle)
	var tip := car.work_tip_world()
	if _carried >= 0:
		site.cargo[_carried].global_position = tip - Vector3.UP * 0.97
		detail = "Over matching outline · drop" if site.over_cargo_pad(_carried, tip) else "Wait for the matching outline"
	else:
		detail = "Hook over crate · hold brake to stow"


func _operate_crane(car: ArcadeCar) -> void:
	if not park_lock:
		if not _parked(car, site.bays[0], 1.0, true):
			detail = "Center the crane and face forward"
			return
		park_lock = true
		_angle = 0
		car.set_work_pose(1.0, _angle)
		action_label = "HOOK"
		objective = "Catch a crate under the moving hook"
		play_tool("crane_hydraulics", 114, 166, 0.50, 0.19, true)
		return
	if work_done == 2 or _stow_legs:
		car.set_work_pose(0)
		park_lock = false
		_stow_legs = false
		stop_tool()
		completed = work_done == 2
		if not completed:
			set_target(site.bays[0], "Park facing forward in the hoist bay", "DEPLOY LEGS")
		return
	var tip := car.work_tip_world()
	if _carried < 0:
		var nearest := 1.05
		for i in site.cargo.size():
			if _delivered[i]:
				continue
			var off := site.cargo[i].to_local(tip)
			var distance := Vector2(off.x, off.z).length()
			if distance <= nearest:
				nearest = distance
				_carried = i
		if _carried >= 0:
			play_tool("hook_latch", 760, 142, 0.19, 0.47)
			action_label = "DROP"
			objective = "Land the %s crate in its outline" % ("square" if _carried == 0 else "long")
		return
	var pad := site.pads[_carried]
	var crate := site.cargo[_carried]
	if site.over_cargo_pad(_carried, tip):
		crate.global_position = pad.global_position
		_delivered[_carried] = true
		work_done += 1
		work_text = "%d / 2 crates landed" % work_done
	else:
		crate.global_position = Vector3(tip.x, site.bays[0].global_position.y, tip.z)
		quality += 1
		detail = "Missed outline · hook the crate again"
	_carried = -1
	play_tool("crate_landing", 146, 46, 0.32, 0.40)
	action_label = "STOW SUPPORTS" if work_done == 2 else "HOOK"
	objective = "Stow the outriggers" if work_done == 2 else "Catch a crate under the moving hook"


func _chute_aligned(car: ArcadeCar) -> bool:
	var offset := site.forms[stage].to_local(car.work_tip_world())
	return absf(offset.x) < Worksite.FORM_LENGTHS[stage] * 0.5 and absf(offset.z) < 0.83


func _advance_mixer(delta: float, car: ArcadeCar) -> void:
	var remaining_load := 1.0 - (work_done + _fill) * 0.5
	drive_factor = 1.0 - 0.30 * remaining_load * clampf(absf(car.angular_velocity.y) * 1.6, 0, 1)
	car.set_work_pose(float(_pouring), 0, _cycle)
	if not _pouring:
		if not _in_contact:
			play_tool("mixer_drum", 58, 78, 0.65, 0.14, true)
			_in_contact = true
		return
	var tip := car.work_tip_world()
	site.concrete_stream.global_position = Vector3(tip.x, (tip.y + 0.16) * 0.5, tip.z)
	site.concrete_stream.scale.y = maxf(0.10, tip.y - 0.16)
	var aligned := _chute_aligned(car)
	if not aligned:
		if not _spilling:
			quality += 1
		_spilling = true
		detail = "Spilling outside form · stop and reposition"
		return
	_spilling = false
	_fill += delta * 0.19
	var limits: Vector2 = _form_limits[stage]
	site.fill_surfaces[stage].position.y = 0.07 + 0.54 * _fill
	detail = "Fill %d%% · stop at %d–%d%%" % [roundi(_fill * 100), roundi(limits.x * 100), roundi(limits.y * 100)]
	if _fill > limits.y:
		quality += 1
		_fill = 0
		site.fill_surfaces[stage].position.y = 0.07
		_stop_pour(car)
		detail = "Overfilled · form emptied for a new pour"


func _stop_pour(car: ArcadeCar) -> void:
	_pouring = false
	_spilling = false
	park_lock = false
	_in_contact = false
	site.concrete_stream.hide()
	car.set_work_pose(0, 0, _cycle)
	stop_tool()
	action_label = "POUR"


func _operate_mixer(car: ArcadeCar) -> void:
	if not _pouring:
		if car.speed_kph > 2.0:
			detail = "Stop before opening the chute"
			return
		_pouring = true
		park_lock = true
		car.set_work_pose(1, 0, _cycle)
		site.concrete_stream.show()
		action_label = "STOP POUR"
		play_tool("concrete_flow", 96, 70, 0.46, 0.92, true)
		return
	_stop_pour(car)
	if _fill < _form_limits[stage].x:
		detail = "Part-filled · continue to the marked range"
		return
	work_done += 1
	stage += 1
	work_text = "%d / 2 molds poured" % work_done
	if stage == 2:
		completed = true
	else:
		_fill = 0
		set_target(site.bays[stage], "Back the chute over form 2", "POUR")
