extends "res://scripts/fleet_duty.gd"

const Yard = preload("res://scripts/haul_yard.gd")
const Parts = preload("res://assets/cars/rally_bodywork.gd")
const CALLS := {
	"city_bus": ["last_bus_v1", "Last Bus by the Bay", "Board and alight at three platforms. Close the doors before pulling away to avoid door faults."],
	"box_truck": ["dock_manifest_v1", "Dock Manifest", "Load two marked consignments. Deliver Sun first, then Wave. Wrong docks and cargo hits count."],
	"flatbed_tow": ["roadside_recovery_v1", "Roadside Recovery", "Line the bed up with the disabled coupe. Winch it aboard and unload in the garage bay. Missed hookups and drops count."],
	"mail_van": ["coastal_post_v1", "Coastal Post", "Match each postcard to its marked box. A missed slot or wrong box counts as a delivery fault."],
	"baggage_tug": ["last_flight_v1", "Last Flight Baggage", "Hitch both carts, take the bend and bring the whole train inside Gate 4. Keep both couplings secure."],
	"refuse_truck": ["alley_collection_v1", "Alley Collection", "Lift three bins and empty them at the transfer hopper. Capacity is two. Full-load pickup attempts count."],
}
const BUS_SHIFT_STOPS := [[24, 61, 104], [48, 96, 151], [69, 116, 166], [21, 78, 138]]
const MAIL_SHIFT_STOPS := [[24, 72], [48, 95, 136], [73, 120], [31, 88, 153]]
const MAIL_SHIFT_MARKS := [[0, 2], [1, 0, 2], [2, 1], [2, 0, 1]]
const BAGGAGE_SHIFT_STOPS := [[135, 228], [147, 237], [153, 252], [166, 267]]

var reversing_trial := false
var failure := ""
var _reversed_into_bay := false
var _bays: Array[Node3D] = []
var _items: Array[Node3D] = []
var _exiting: Array[Node3D] = []
var _cards: Array[Node3D] = []
var _waste: Array[Node3D] = []
var _phase := ""
var _elapsed := 0.0
var _second_sound := false
var _duration := 0.0
var _load := 0
var _collected := 0
var _cargo_hits := 0
var _door_open := false
var _throttle_held := false
var _coupled := 0
var _echo_player: AudioStreamPlayer
var _echo_delay := 0.0
var _hint_time := 0.0
var _tow_car: ArcadeCar
var _unloaded_com := Vector3.ZERO
var _unloaded_mode := RigidBody3D.CENTER_OF_MASS_MODE_AUTO
var _post_marks := [0, 1, 2]
var _baggage_gate := "Gate 4"


func setup(vehicle_id: String, track: RacingTrack) -> void:
	reversing_trial = vehicle_id == "apron_reverse_v1"
	if reversing_trial:
		vehicle_id = "baggage_tug"
	super.setup(vehicle_id, track)
	match vehicle_id:
		"city_bus":
			metric_unit = "door faults"
			var stops: Array = [24, 60, 103] if shift_seed < 0 else BUS_SHIFT_STOPS[shift_seed % BUS_SHIFT_STOPS.size()]
			for i in 3:
				var curb := 2.1 if shift_seed < 0 else 3.9
				var bay := make_bay(stops[i], ["FERRY", "MARKET", "PIER"][i], curb, Vector2(3.8, 9))
				_bays.append(bay)
				Yard.platform(bay)
				_items.append(Yard.passenger(bay, Vector3(2.72, 0.23, -2.1), Yard.COLORS[i]))
				var exiting := Yard.passenger(bay, Vector3(1.0, 0.23, -0.65), Yard.IVORY)
				exiting.hide()
				_exiting.append(exiting)
		"box_truck":
			metric_unit = "cargo faults"
			for i in 3:
				var bay := make_bay([22, 59, 100][i], ["LOAD", "SUN DOCK", "WAVE DOCK"][i], 1.8)
				_bays.append(bay)
				Yard.dock(bay, i - 1)
			for i in 2:
				_items.append(Yard.parcel(_bays[0], Vector3(3.15, 0.8, 0.9 - 1.7 * i), i))
		"flatbed_tow":
			metric_unit = "recovery faults"
			_setup_flatbed()
			var coupe := Parts.comet(Yard.RED)
			_bays[0].add_child(coupe)
			coupe.position = Vector3(0, 0.04, 4.55)
			coupe.rotation.y = PI
			_items.append(coupe)
		"mail_van":
			metric_unit = "missed slots"
			var stops: Array = [24, 56, 92]
			if shift_seed >= 0:
				var route := shift_seed % MAIL_SHIFT_STOPS.size()
				stops = MAIL_SHIFT_STOPS[route]
				_post_marks = MAIL_SHIFT_MARKS[route]
			for i in stops.size():
				var mark: int = _post_marks[i]
				var curb := 2.25 if shift_seed < 0 else 4.8
				var bay := make_bay(stops[i], Yard.MARKS[mark], curb, Vector2(3.8, 5))
				_bays.append(bay)
				_items.append(Yard.mailbox(bay, mark))
				_cards.append(Yard.postcard(self, mark))
		"baggage_tug":
			metric_unit = "uncouplings"
			_echo_player = AudioStreamPlayer.new()
			add_child(_echo_player)
			_echo_player.volume_db = -22
			if reversing_trial:
				metric_unit = "max hitch angle"
				var origin := track.sample_transform(0)
				var line := make_bay(0, "PULL-UP LINE", 0, Vector2(4, 0.18))
				line.global_transform = origin.translated_local(Vector3(0, 0, -19))
				var bay := make_bay(0, "REVERSE BAY", 0, Vector2(3, 5))
				bay.global_transform = origin.translated_local(Vector3(0, 0, -12))
				_bays.append_array([line, bay])
				var wagon := Yard.cart(self, Vector3.ZERO)
				wagon.global_transform = origin.translated_local(Vector3(0, 0.02, 7))
				_items.append(wagon)
				_show_order()
				return
			var stops: Array = [143, 228]
			var carts := 2
			if shift_seed >= 0:
				var route := shift_seed % BAGGAGE_SHIFT_STOPS.size()
				stops = BAGGAGE_SHIFT_STOPS[route]
				_baggage_gate = "Gate %d" % (4 + route)
				carts = 1 + route % 2
			_bays.append(make_bay(stops[0], "BAGGAGE", 0.6, Vector2(4.5, 16)))
			_bays.append(make_bay(stops[1], _baggage_gate.to_upper(), 0.6, Vector2(6.2, 16)))
			for i in carts:
				_items.append(Yard.cart(_bays[0], Vector3(0, 0.02, 3.05 + 2.95 * i), i))
			for x: float in [-3.08, 3.08]:
				Parts.block(_bays[1], Vector3(x, 1.84, 0), Vector3(0.13, 3.68, 0.13), Yard.TEAL)
			Parts.block(_bays[1], Vector3(0, 3.65, 0), Vector3(6.25, 0.25, 0.18), Yard.GOLD)
		"refuse_truck":
			metric_unit = "full-load attempts"
			_bays = _refuse_bays()
			for i in 3:
				_items.append(Yard.refuse_bin(_bays[i], i))
			Yard.hopper(_bays[3])
			for i in 3:
				var bale := Parts.block(_bays[3], Vector3.ZERO, Vector3(0.79, 0.54, 0.66), Yard.COLORS[i])
				bale.hide()
				_waste.append(bale)
	_show_order()


func _refuse_bays() -> Array[Node3D]:
	var bays: Array[Node3D] = []
	for i in 3:
		bays.append(make_bay([23, 51, 92][i], "BIN %d" % (i + 1), 1.7))
	bays.append(make_bay(72, "TRANSFER", -2.0))
	return bays



func _setup_flatbed() -> void:
	_bays.append(make_bay(27, "BREAKDOWN", 1.0, Vector2(4, 10)))
	_bays.append(make_bay(89, "GARAGE", -1.6, Vector2(4.8, 16.2)))
	for x: float in [-2.3, 2.3]:
		Parts.block(_bays[1], Vector3(x, 1.6, 4.75), Vector3(0.17, 3.2, 0.17), Yard.TEAL)
	Parts.block(_bays[1], Vector3(0, 3.24, 4.75), Vector3(4.77, 0.15, 0.17), Yard.TEAL)


func describe_quality(value: float) -> String:
	if reversing_trial:
		return "%.1f° max hitch angle" % value
	if value == 1:
		return "1 %s" % metric_unit.trim_suffix("s")
	return super.describe_quality(value)


func quality_scale() -> float:
	return 10.0 if reversing_trial else super.quality_scale()


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if completed:
		return
	if _vehicle_id == "city_bus" and _door_open:
		if throttle_input > 0.15 and not _throttle_held:
			quality += 1
			_feedback("Close the doors before departure")
		_throttle_held = throttle_input > 0.15
	if _vehicle_id == "flatbed_tow" and _load == 1 and _phase != "unload tow":
		_items[0].global_transform = _bed_pose(car)
	if _vehicle_id == "baggage_tug":
		if _echo_delay > 0:
			_echo_delay -= delta
			if _echo_delay <= 0:
				_echo_player.play()
		var previous := _items[0].global_position
		_follow_carts(car)
		if reversing_trial:
			_advance_reverse(delta, car, previous)
			return
		if _coupled < _items.size():
			target_position = _items[_coupled].to_global(Vector3(0, 0, -3.05 if _coupled == 0 else -6.0))
	if _phase != "":
		_elapsed = minf(_elapsed + delta, _duration)
		var sound_at := 0.82 if _phase == "winch" or _phase == "unload tow" else 0.45
		if not _second_sound and _elapsed >= _duration * sound_at:
			_second_sound = true
			match _phase:
				"board", "close doors":
					play_tool("door_air", 154, 71, 0.24, 0.93)
				"load freight", "unload freight":
					play_tool("dock_plate", 130, 48, 0.30, 0.65)
				"winch":
					play_tool("winch_lock", 550, 86, 0.22, 0.49)
				"unload tow":
					play_tool("winch_release", 470, 98, 0.24, 0.45)
				"post":
					play_tool("postal_slot", 220, 64, 0.24, 0.78)
				"lift bin":
					play_tool("bin_compact", 122, 41, 0.43, 0.56)
		var fraction := _elapsed / _duration
		_move_equipment(car, fraction)
		if fraction >= 1.0:
			_finish_operation(car)
		return
	if _vehicle_id == "refuse_truck":
		action_label = "UNLOAD WASTE" if _load == 2 or _collected == 3 or _can_unload_waste(car) else "LIFT BIN"
	_hint_time = maxf(0.0, _hint_time - delta)
	if _hint_time == 0:
		detail = _idle_detail(roundi(car.global_position.distance_to(target_position)))


func _idle_detail(distance: int) -> String:
	var marker := "%d m to marker" % distance
	match _vehicle_id:
		"box_truck":
			return marker + " · %d aboard · %d cargo hits" % [_load, _cargo_hits]
		"refuse_truck":
			return marker + " · %d/2 aboard" % _load
		"baggage_tug":
			var carts := 2 if reversing_trial else _items.size()
			return marker + " · %d/%d coupled" % [_coupled, carts]
	return marker


func operate(car: ArcadeCar) -> void:
	if completed or _phase != "":
		return
	match _vehicle_id:
		"city_bus":
			if _door_open:
				_begin("close doors", 0.48, "Doors closing")
				play_tool("doors_close", 820, 580, 0.21, 0.07)
			elif not _aligned(car, _bays[stage], 1.0, 2.5, 0.92):
				quality += 1
				_feedback("Stop parallel with the platform")
			else:
				_door_open = true
				_throttle_held = false
				_begin("board", 1.5, "Passengers boarding and alighting")
				play_tool("door_chime", 620, 1000, 0.28, 0.04)
		"box_truck":
			if not _aligned(car, _bays[stage], 2.1, 3.0):
				for i in range(1, 3):
					if stage > 0 and i != stage and _aligned(car, _bays[i], 2.4, 3.6):
						quality += 1
						_feedback("Wrong dock · manifest needs " + Yard.MARKS[stage - 1])
						return
				_feedback("Stop inside the marked loading bay")
				return
			_begin("load freight" if stage == 0 else "unload freight", 1.2, "Moving consignments")
			play_tool("cargo_latch", 730, 180, 0.17, 0.55)
		"flatbed_tow":
			var failure_message := _tow_alignment_failure(car)
			if not failure_message.is_empty():
				quality += 1
				_feedback(failure_message)
				return
			_begin("winch" if stage == 0 else "unload tow", 1.65, _tow_operation_message())
			play_tool("flatbed_winch", 108, 206, 0.48, 0.27, true)
		"mail_van":
			var slot := car.work_tip_world()
			var along := car.to_local(_items[stage].global_position)
			if along.x < 0.6 or slot.distance_to(_items[stage].to_global(Vector3(-0.45, 1.48, 0))) > 2.5:
				quality += 1
				_feedback("Bring the side hatch alongside " + Yard.MARKS[_post_marks[stage]])
				return
			if car.speed_kph > 3.0:
				_feedback("Slow down at the postbox")
				return
			_begin("post", 0.65, "Posting " + Yard.MARKS[_post_marks[stage]])
			_cards[stage].show()
			play_tool("postal_bell", 870, 1220, 0.19, 0.025)
		"baggage_tug":
			_operate_cart(car)
		"refuse_truck":
			if _can_unload_waste(car):
				_begin("tip load", 1.18, "Emptying at transfer")
				play_tool("tip_load", 170, 56, 0.88, 0.62)
			elif _collected < 3 and _aligned(car, _bays[_collected], 1.6, 2.6):
				if _load == 2:
					quality += 1
					_feedback("Body full · empty at transfer")
					return
				_begin("lift bin", 1.6, "Lift and compact")
				play_tool("bin_lift", 138, 390, 0.58, 0.22)
			else:
				_feedback("Stop at the marked bin or transfer hopper")


func _can_unload_waste(car: ArcadeCar) -> bool:
	return _load > 0 and _aligned(car, _bays[3], 2.1, 3)


func register_impact(impact: float) -> void:
	if completed:
		return
	if _vehicle_id == "box_truck" and _load > 0 and impact > 2.5:
		_cargo_hits += 1
		quality += 1
		_feedback("%d cargo hits" % _cargo_hits)
	if _vehicle_id == "baggage_tug" and not reversing_trial and _phase == "" and _coupled > 0 and impact > 4.0:
		_uncouple()


func _aligned(car: ArcadeCar, bay: Node3D, width: float, length: float, heading: float = 0.65) -> bool:
	var local := bay.to_local(car.global_position)
	return car.speed_kph <= 2.5 and absf(local.x) <= width and absf(local.z) <= length and car.global_basis.z.dot(bay.global_basis.z) >= heading


func _tow_alignment_failure(car: ArcadeCar) -> String:
	var aligned := _aligned(car, _bays[stage], 0.95 if stage == 0 else 1.45, 1.45, 0.94)
	if stage == 0:
		var nose := _items[0].to_global(Vector3(0, 0.35, 1.53))
		var gap := (car.work_tip_world() - nose).slide(Vector3.UP)
		aligned = aligned and gap.length() < 1.4
	return "" if aligned else "Align the rear of the bed inside the marked bay"


func _tow_operation_message() -> String:
	return "Winch running"


func _feedback(message: String) -> void:
	detail = message
	_hint_time = 2.0


func _begin(operation: String, duration: float, message: String) -> void:
	_phase = operation
	_elapsed = 0
	_second_sound = false
	_duration = duration
	park_lock = true
	detail = message
	action_label = ""


func _bed_pose(car: ArcadeCar) -> Transform3D:
	return car.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.34, 0.90))


func _tow_drop_pose(car: ArcadeCar) -> Transform3D:
	var rear := car.to_global(Vector3(0, 0, 4.95))
	rear.y = _bays[1].global_position.y + 0.04
	return Transform3D(Basis(Vector3.UP, car.global_rotation.y + PI), rear)


func _move_equipment(car: ArcadeCar, t: float) -> void:
	var opening := minf(t * 4, 1)
	var stroke := minf(opening, (1.0 - t) * 4)
	match _phase:
		"board":
			car.set_work_pose(opening)
			var from := _bays[stage].to_global(Vector3(2.72, 0.23, -2.1))
			var door := car.to_global(Vector3(0.77, -0.34, -2.2))
			_items[stage].global_position = from.lerp(door, smoothstep(0.15, 0.93, t))
			_exiting[stage].visible = t > 0.18
			var rear := car.to_global(Vector3(0.80, -0.34, -0.72))
			_exiting[stage].global_position = rear.lerp(_bays[stage].to_global(Vector3(3.2, 0.23, 0.75)), smoothstep(0.16, 0.88, t))
		"close doors":
			car.set_work_pose(1.0 - t)
		"load freight", "unload freight":
			car.set_work_pose(stroke)
			var loading := _phase == "load freight"
			for i in range(0 if loading else stage - 1, 2 if loading else stage):
				var dock := _bays[stage].to_global(Vector3(3.15, 0.8, 0.9 - 1.7 * i))
				var cargo := car.to_global(Vector3(0, 0.34, 0.55 + i))
				var rear := car.to_global(Vector3(0, 0.22, 3.0))
				var p := smoothstep(0.15, 0.87, t) if loading else 1 - smoothstep(0.15, 0.87, t)
				_items[i].show()
				_items[i].global_position = dock.lerp(rear, p * 2) if p < 0.5 else rear.lerp(cargo, (p - 0.5) * 2)
		"winch", "unload tow":
			car.set_work_pose(stroke)
			var parked := _bays[stage].global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.04, 4.55))
			if stage == 1:
				parked = _tow_drop_pose(car)
			var p := smoothstep(0.16, 0.83, t)
			_items[0].global_transform = parked.interpolate_with(_bed_pose(car), p if stage == 0 else 1.0 - p)
		"post":
			car.set_work_pose(stroke)
			var hatch := car.work_tip_world()
			var slot := _items[stage].to_global(Vector3(-0.28, 1.47, 0))
			_cards[stage].global_position = hatch.lerp(slot, smoothstep(0.0, 0.89, t))
		"lift bin":
			car.set_work_pose(stroke, 0, t)
			var bay := _bays[_collected]
			var spot := bay.to_global(Vector3(1.50, 0, 2.9))
			var hook := car.work_tip_world()
			var up := sin(PI * smoothstep(0.19, 0.87, t))
			_items[_collected].global_position = spot.lerp(hook, stroke) + Vector3.UP * 1.65 * up
			_items[_collected].rotation.x = -2.2 * up
		"tip load":
			car.set_work_pose(stroke, 0, t)
			for i in range(_collected - _load, _collected):
				var bale := _waste[i]
				bale.visible = t > 0.18
				var landing := _bays[3].to_global(Vector3(3.4, 0.96, 1.22 + i * 0.90))
				var throw_progress := smoothstep(0.18, 0.93, t)
				bale.global_position = car.work_tip_world().lerp(landing, throw_progress) + Vector3.UP * sin(PI * throw_progress) * 1.6


func _finish_operation(car: ArcadeCar) -> void:
	var finished := _phase
	_phase = ""
	park_lock = false
	match finished:
		"board":
			park_lock = true
			_items[stage].hide()
			action_label = "CLOSE DOORS"
			objective = "Close doors at " + ["Ferry", "Market", "Pier"][stage]
			return
		"close doors":
			_door_open = false
			work_done += 1
			stage += 1
		"load freight":
			for item in _items:
				item.hide()
			_load = 2
			drive_factor = 0.68
			stage = 1
		"unload freight":
			_load -= 1
			work_done += 1
			stage += 1
			drive_factor = 1.0 - 0.16 * _load
		"winch":
			_tow_car = car
			_unloaded_mode = car.center_of_mass_mode
			_unloaded_com = car.center_of_mass
			car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
			car.center_of_mass = _unloaded_com + Vector3(0, 0, 0.48)
			_load = 1
			drive_factor = 0.73
			stage = 1
		"unload tow":
			_restore_tow()
			stage = 2
			work_done = 1
		"post":
			_cards[stage].hide()
			stage += 1
			work_done += 1
		"lift bin":
			_collected += 1
			_load += 1
			drive_factor = 1.0 - 0.17 * _load
			stage += 1
		"release train":
			_coupled = 0
			work_done = _items.size()
			car.set_work_pose(0.0)
			stage += 1
		"tip load":
			work_done += _load
			_load = 0
			drive_factor = 1
			stage += 1
	_show_order()


func _show_order() -> void:
	match _vehicle_id:
		"city_bus":
			work_text = "%d/3 stops" % work_done
			if stage < 3:
				set_target(_bays[stage], "Align at " + ["Ferry", "Market", "Pier"][stage], "OPEN DOORS")
		"box_truck":
			work_text = "%d/2 consignments" % work_done
			if stage == 0:
				set_target(_bays[0], "Collect Sun and Wave at the loading dock", "LOAD CARGO")
			elif stage < 3:
				set_target(_bays[stage], "Deliver " + Yard.MARKS[stage - 1] + " to its dock", "DELIVER CARGO")
		"flatbed_tow":
			work_text = "%d/1 vehicle" % work_done
			if stage < 2:
				_show_tow_order()
		"mail_van":
			work_text = "%d/%d postcards" % [work_done, _items.size()]
			if stage < _items.size():
				set_target(_bays[stage], "Post the " + Yard.MARKS[_post_marks[stage]] + " card", "POST CARD")
		"baggage_tug":
			if reversing_trial:
				work_text = "%d/1 cart parked" % work_done
				match stage:
					0:
						set_target(_items[0], "Reverse the hitch to the empty cart", "COUPLE")
					1:
						set_target(_bays[0], "Pull the cart straight over the line", "UNCOUPLE")
					2:
						set_target(_bays[1], "Reverse the cart fully into the bay and stop", "UNCOUPLE")
				return
			work_text = "%d/%d carts at gate" % [work_done, _items.size()]
			if work_done < _items.size():
				if _coupled < _items.size():
					set_target(_items[_coupled], "Back the hitch up to cart %d" % (_coupled + 1), "COUPLE")
				else:
					var instruction := "Pull both carts inside Gate 4" if shift_seed < 0 else AppLocale.t("Pull the cart train inside %s") % AppLocale.t(_baggage_gate)
					set_target(_bays[1], instruction, "UNCOUPLE")
		"refuse_truck":
			work_text = "%d/3 bins transferred" % work_done
			if _load == 2 or _collected == 3:
				set_target(_bays[3], "Unload at the transfer hopper", "UNLOAD WASTE")
			else:
				set_target(_bays[_collected], "Collect bin %d" % (_collected + 1), "LIFT BIN")
	completed = work_done == {"city_bus": 3, "box_truck": 2, "flatbed_tow": 1, "mail_van": _items.size(), "baggage_tug": _items.size(), "refuse_truck": 3}[_vehicle_id]
	if completed:
		action_label = ""
		objective = "Shift complete"


func _show_tow_order() -> void:
	set_target(_bays[stage], "Park just ahead of the coupe" if stage == 0 else "Unload in the garage bay", "WINCH" if stage == 0 else "UNLOAD")


func _follow_carts(car: ArcadeCar) -> void:
	var hitch := car.work_tip_world()
	for i in _coupled:
		var wagon := _items[i]
		hitch.y = wagon.global_position.y
		var drawbar := hitch.direction_to(wagon.global_position)
		if drawbar.length_squared() > 0.01:
			wagon.global_basis = Basis.looking_at(-drawbar, Vector3.UP)
			wagon.global_position = hitch + drawbar * 1.70
		hitch = wagon.to_global(Vector3(0, 0, 1.25))
	if not reversing_trial and _coupled == _items.size() and _phase == "":
		var near_gate := car.global_position.distance_to(_bays[1].global_position) < 13.5
		action_label = "HAND OVER" if near_gate else "UNCOUPLE"


func _operate_cart(car: ArcadeCar) -> void:
	if (reversing_trial and car.speed_kph >= 1.0) or car.speed_kph > 2.5:
		_feedback("Stop before operating the hitch")
		return
	if reversing_trial and _coupled == 1:
		if stage == 2 and _reversed_into_bay and _cart_in_bay():
			_coupled = 0
			_coupling_sound(false)
			car.set_work_pose(0.0)
			completed = true
			work_done = 1
			work_text = "1/1 cart parked"
		else:
			_feedback("Pull straight over the line first" if stage == 1 else "Reverse all four corners inside the bay")
		return
	if _coupled < _items.size():
		var wagon := _items[_coupled]
		var leader: Node3D = car if _coupled == 0 else _items[0]
		var hitch := car.work_tip_world() if _coupled == 0 else leader.to_global(Vector3(0, 0, 1.25))
		var eye := wagon.to_global(Vector3(0, 0, -1.7))
		var gap := Vector2(hitch.x - eye.x, hitch.z - eye.z).length()
		var max_gap := 0.18 if reversing_trial else 1.28
		var min_alignment := 0.98 if reversing_trial else 0.78
		if gap > max_gap or wagon.global_basis.z.dot(leader.global_basis.z) < min_alignment:
			_feedback("Line the rear coupling up with the cart drawbar")
			return
		_coupled += 1
		car.set_work_pose(1.0)
		drive_factor = 1.0 - 0.09 * _coupled
		_coupling_sound(true)
		stage += 1
		_show_order()
	elif car.global_position.distance_to(_bays[1].global_position) < 13.5:
		var train: Array[Node3D] = [car]
		train.append_array(_items)
		for body in train:
			for x: float in [-0.8, 0.8]:
				for z: float in [-1.25, 1.25]:
					var corner := _bays[1].to_local(body.to_global(Vector3(x, 0, z)))
					if absf(corner.x) > 3.1 or absf(corner.z) > 8.0:
						_feedback("Pull the last cart completely inside the gate")
						return
		_begin("release train", 0.55, "Gate crew accepting both carts" if shift_seed < 0 else "Gate crew accepting baggage")
		_coupling_sound(false)
	else:
		_uncouple()


func _advance_reverse(delta: float, car: ArcadeCar, previous: Vector3) -> void:
	var wagon := _items[0]
	_hint_time = maxf(_hint_time - delta, 0.0)
	if _coupled == 0:
		if _hint_time == 0.0:
			var eye := wagon.to_global(Vector3(0, 0, -1.70))
			var gap := (car.work_tip_world() - eye).slide(Vector3.UP).length()
			detail = "Hitch gap %.2f m · align and stop" % gap
		target_position = wagon.to_global(Vector3(0, 0, -3.05))
		return
	var heading := wagon.global_basis.z.slide(Vector3.UP).normalized()
	var angle := rad_to_deg(heading.angle_to(car.global_basis.z.slide(Vector3.UP).normalized()))
	quality = maxf(quality, angle)
	if angle > 60.0:
		failure = "Hitch folded past 60°"
		return
	if stage == 1:
		var line := _bays[0]
		var at := line.to_local(wagon.global_position)
		if line.to_local(previous).z > 0.0 and at.z <= 0.0 and absf(at.x) < 1.2 and heading.dot(line.global_basis.z) > 0.97 and angle < 10.0:
			stage = 2
			_show_order()
	elif stage == 2:
		var bay := _bays[1]
		var at := bay.to_local(wagon.global_position)
		if car.reverse_gear and bay.to_local(previous).z < -2.5 and at.z >= -2.5 and absf(at.x) < 1.5 and heading.dot(bay.global_basis.z) > 0.8:
			_reversed_into_bay = true
		elif absf(at.x) > 1.5 or absf(at.z) > 2.5:
			_reversed_into_bay = false
	if _hint_time == 0.0:
		detail = "Hitch %.1f° · limit 60°" % angle


func _cart_in_bay() -> bool:
	for x: float in [-0.84, 0.84]:
		for z: float in [-1.82, 1.125]:
			var corner := _bays[1].to_local(_items[0].to_global(Vector3(x, 0, z)))
			if absf(corner.x) > 1.5 or absf(corner.z) > 2.5:
				return false
	return true


func _uncouple() -> void:
	_coupled -= 1
	quality += 1
	drive_factor = 1.0 - 0.09 * _coupled
	_coupling_sound(false)
	_show_order()
	_feedback("Cart released · return to its drawbar")


func _coupling_sound(coupling: bool) -> void:
	if coupling:
		play_tool("hitch_lock", 510, 85, 0.16, 0.34)
	else:
		play_tool("hitch_release", 240, 64, 0.19, 0.50)
	_echo_player.stream = _tool_player.stream
	_echo_delay = 0.19


func pause_tool(paused: bool) -> void:
	super.pause_tool(paused)
	if _vehicle_id == "baggage_tug":
		_echo_player.stream_paused = paused


func stop_tool() -> void:
	super.stop_tool()
	if _vehicle_id == "baggage_tug":
		_echo_delay = 0
		_echo_player.stop()


func _restore_tow() -> void:
	if is_instance_valid(_tow_car):
		_tow_car.center_of_mass = _unloaded_com
		_tow_car.center_of_mass_mode = _unloaded_mode
	_tow_car = null
	_load = 0
	drive_factor = 1


func _exit_tree() -> void:
	if _tow_car != null:
		_restore_tow()
