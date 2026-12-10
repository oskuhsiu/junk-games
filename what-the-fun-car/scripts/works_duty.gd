extends "res://scripts/fleet_duty.gd"

signal handoff_requested

const WORKS_SCENERY = preload("res://scripts/works_scenery.gd")
const CALLS := {
	"excavator": ["drain_clearance_v1", "Drain Clearance", "Dig two blockages. Tip each scoop over its yellow hopper. Spilled scoops count against you."],
	"forklift": ["shelf_restock_v1", "Shelf Restock", "Rack A goes low and B goes high. Withdraw the forks after each placement. Avoid wrong shelf drops."],
	"farm_tractor": ["seed_rows_v1", "Seed Day", "Lower the drill on three furrows. Lift at the headlands. Seeds outside the furrows count against you."],
	"broadcast_truck": ["coast_uplink_v1", "Coast Uplink", "Park on each pad facing the clearest signal. Raise the dish and hold the link. Weak-signal seconds count against you."],
	"parade_tank": ["heritage_display_v1", "Heritage Display", "Thread the exhibition gates in order and park for two photos. Leave the cones standing."]
}
const PHOTO_STAGE := [2, 4]
const PARK_SPEED := 2.0
const SHIFT_FIELDS := [32.0, 64.0, 88.0, 124.0]
const SHIFT_FURROWS := [[0, 1], [1, 2], [0, 2], [0, 1, 2]]
const SHIFT_FURROW_LENGTHS := [6, 5, 6, 5]
const SHIFT_RELAYS := [[24.0, 70.0], [45.0, 89.0], [63.0, 116.0], [91.0, 154.0]]
const SHIFT_RELAY_HEADINGS := [[0.19, -0.36], [-0.28, 0.25], [0.35, 0.18], [-0.37, 0.31]]
const SHIFT_LINK_SECONDS := [2.4, 3.7, 3.0, 4.3]

enum RelayStep { DIG, STOW, STOWING, HANDOFF, LOAD, DELIVER }
var relay := false
var relay_step := RelayStep.DIG
var bays: Array[Node3D] = []
var _props := WORKS_SCENERY.new()
var _pieces: Array[Node3D] = []
var _bins: Array[Node3D] = []
var _load: Node3D
var _phase_time := 0.0
var _swing := 0.0
var _lifting := false
var _fork_height := 0.0
var _bad_rack := -1
var _placed := false
var _spill: Node3D
var _withdraw_from := Vector3.ZERO
var _drill_down := false
var _seeds: Dictionary[Vector2i, bool] = {}
var _outside_seeds: Dictionary[Vector2i, bool] = {}
var _furrows := PackedInt32Array([0, 1, 2])
var _furrow_length := 6
var _link_seconds := 0.0
var _segment_seconds := 3.0
var _sound_due := 0.0
var _snap_seconds := 0.0
var _last_vehicle_pos := Vector3.ZERO
var _display_cones: Array[RigidBody3D] = []
var _fallen: Dictionary[RigidBody3D, bool] = {}
var _cone_stands: Dictionary[RigidBody3D, Vector3] = {}


func setup(vehicle_id: String, track: RacingTrack) -> void:
	relay = vehicle_id == "soil_relay_v1"
	if relay:
		vehicle_id = "excavator"
	super.setup(vehicle_id, track)
	add_child(_props)
	_props.set_process(false)
	match vehicle_id:
		"excavator":
			_setup_excavator()
			_load = _props.bucket_load(self)
			_load.hide()
		"forklift":
			metric_unit = "wrong drops"
			for i in 2:
				var pickup := make_bay(18 + i * 39, ["LOAD A","LOAD B"][i], -2.6)
				var rack := make_bay(36 + i * 39, ["RACK A","RACK B"][i], 2.0)
				bays.append_array([pickup, rack])
				_pieces.append(_props.pallet(pickup, i))
				_props.rack(rack, i)
		"farm_tractor":
			metric_unit = "off-row cells"
			var distance := 32.0
			if shift_seed >= 0:
				var route := shift_seed % SHIFT_FIELDS.size()
				distance = SHIFT_FIELDS[route]
				_furrows = PackedInt32Array(SHIFT_FURROWS[route])
				_furrow_length = SHIFT_FURROW_LENGTHS[route]
			var plot := make_bay(distance, "SEED FIELD", 0.0, Vector2(14, 3))
			bays.append(plot)
			_props.field(plot, _furrows, _furrow_length)
		"broadcast_truck":
			metric_unit = "signal loss"
			metric_seconds = true
			var distances := [27.0, 70.0]
			var headings := [0.23, -0.36]
			if shift_seed >= 0:
				var route := shift_seed % SHIFT_RELAYS.size()
				distances = SHIFT_RELAYS[route]
				headings = SHIFT_RELAY_HEADINGS[route]
				_segment_seconds = SHIFT_LINK_SECONDS[route]
			for i in 2:
				var bay := make_bay(distances[i], "RELAY %02d" % (i + 1), 0.0, Vector2(7, 8))
				bay.rotate_y(headings[i])
				bays.append(bay)
				_props.relay(bay, i)
		"parade_tank":
			metric_unit = "fallen cones"
			_props.exhibition_fence(track.sample_transform(-9.0))
			_props.exhibition_fence(track.sample_transform(99.0))
			for i in 5:
				var photo := i in PHOTO_STAGE
				var bay := make_bay(20 + i * 16, "PHOTO" if photo else "GATE", [-2.8, 2.7, 0.0, -2.8, 1.2][i], Vector2(5.2, 7.8 if photo else 1.0))
				bays.append(bay)
				_props.bunting(bay)
				if photo:
					bay.rotate_y([0.24, -0.37][PHOTO_STAGE.find(i)])
					_pieces.append(_props.display_bay(bay))
				else:
					for side: float in [-1, 1]:
						var cone := track.road_props[0].duplicate() as RigidBody3D
						cone.transform = Transform3D(Basis.IDENTITY, Vector3(side * 2.6, 0, 0))
						bay.add_child(cone)
						_display_cones.append(cone)
			_display_cones.append_array(track.road_props)
			for cone in _display_cones:
				_cone_stands[cone] = cone.global_position
			_last_vehicle_pos = track.get_spawn_transform().origin
	_show_work()


func _setup_excavator() -> void:
	metric_unit = "operation errors" if relay else "spilled scoops"
	for i in (1 if relay else 2):
		_add_drain(make_bay(21 + i * 28, "DRAIN %d" % (i + 1)))
	if relay:
		bays.append(make_bay(26, "LOAD SOIL", 3.2, Vector2(5.2, 8)))
		bays.append(make_bay(64, "SOIL DELIVERY", 1.6, Vector2(5.2, 8)))


func _add_drain(bay: Node3D) -> void:
	bays.append(bay)
	var parts := _props.drain(bay)
	_pieces.append(parts[0])
	_bins.append(parts[1])


func describe_quality(value: float) -> String:
	if metric_seconds or value != 1.0:
		return super.describe_quality(value)
	return "1 " + metric_unit.trim_suffix("s")


func _show_work() -> void:
	match _vehicle_id:
		"excavator":
			work_text = "Excavator · clear the drain" if relay else "%d / 2 drains" % work_done
			if not completed:
				set_target(bays[stage], "Park facing the soil in drain %d" % (stage + 1), "DIG")
		"forklift":
			work_text = "%d / 2 pallets" % work_done
			if not completed:
				set_target(bays[stage * 2], "Line up the forks with pallet %s" % ["A", "B"][stage], "FORK PALLET")
		"farm_tractor":
			work_text = "%d / %d furrow cells" % [work_done, _furrows.size() * _furrow_length]
			if not completed:
				_seed_target()
		"broadcast_truck":
			work_text = "%d / 2 links" % work_done
			if not completed:
				set_target(bays[stage], "Find a clear heading at relay %d" % (stage + 1), "RAISE DISH")
		"parade_tank":
			work_text = "%d / 2 photos" % work_done
			if not completed:
				set_target(bays[stage], "Park inside the outline facing its arrow" if stage in PHOTO_STAGE else "Drive between the marked cones")
	if completed:
		objective = "Shift complete"
		action_label = ""


func advance(delta: float, car: ArcadeCar, _brake_input: float) -> void:
	if completed:
		return
	if relay and relay_step != RelayStep.DIG:
		_advance_relay(delta, car)
		return
	match _vehicle_id:
		"excavator":
			if _load.visible:
				if _phase_time < 0.42 and _phase_time + delta >= 0.42:
					play_tool("carriage_swing", 89, 154, 0.37, 0.20, true)
				_phase_time += delta
				_swing = -1.5 * (0.5 - 0.5 * cos(_phase_time * 1.8))
				_pose_loaded_bucket(car)
				detail = "Hopper aligned · tip now" if _over_bin(car) else "Wait for the bucket to swing over yellow"
			else:
				detail = "Stop with the bucket facing the mound" if not _digger_ready(car) else "Bucket at the blockage"
		"forklift":
			_advance_forks(delta, car)
		"farm_tractor":
			_advance_drill(delta, car)
		"broadcast_truck":
			_advance_link(delta, car)
		"parade_tank":
			_advance_display(delta, car)


func operate(car: ArcadeCar) -> void:
	if completed:
		return
	if relay and relay_step != RelayStep.DIG:
		_operate_relay(car)
		return
	match _vehicle_id:
		"excavator":
			if _load.visible:
				var caught := _over_bin(car)
				park_lock = false
				_load.hide()
				play_tool("soil_tipping", 142, 61, 0.46, 0.89)
				if caught:
					_bins[stage].show()
					if relay:
						relay_step = RelayStep.STOW
						work_done = 1
						park_lock = true
						set_target(bays[0], "Stow the empty bucket before changing vehicles", "STOW")
						return
					work_done += 1
					stage += 1
					if stage == _pieces.size():
						_on_blockages_cleared(car)
					else:
						car.set_work_pose(0.0)
				else:
					car.set_work_pose(0.0)
					quality += 1.0
					_spill = _props.bucket_load(self)
					_spill.global_position = _load.global_position.slide(Vector3.UP) + Vector3.UP * 0.22
					_pieces[stage].show()
				_show_work()
			elif _digger_ready(car):
				park_lock = true
				if _spill != null:
					_spill.queue_free()
					_spill = null
				_pieces[stage].hide()
				_phase_time = 0.0
				_swing = 0.0
				_load.show()
				_pose_loaded_bucket(car)
				objective = "Tip the loaded bucket over the yellow hopper"
				action_label = "TIP"
				play_tool("digging_teeth", 177, 50, 0.43, 0.72)
			elif relay:
				quality += 1
		"forklift":
			_operate_forks(car)
		"farm_tractor":
			_drill_down = not _drill_down
			car.set_work_pose(1.0 if _drill_down else 0.0)
			drive_factor = 0.65 if _drill_down else 1.0
			if not _drill_down:
				stop_tool()
				completed = work_done == _furrows.size() * _furrow_length
			_show_work()
		"broadcast_truck":
			if park_lock:
				park_lock = false
				car.set_work_pose(0.0)
				stop_tool()
				if _link_seconds >= _segment_seconds:
					stage += 1
					work_done += 1
					completed = stage == 2
				_link_seconds = 0.0
				_show_work()
			elif _near(bays[stage], car, 3.2) and car.speed_kph <= PARK_SPEED:
				park_lock = true
				car.set_work_pose(1.0)
				action_label = "STOW DISH"
				objective = "Hold the signal until the segment is on tape"
				_sound_due = 0.0


func _pose_loaded_bucket(car: ArcadeCar) -> void:
	car.set_work_pose(_loaded_deployment(), _swing, 1.0)
	_load.global_position = car.work_tip_world()


func _loaded_deployment() -> float:
	return 1.0


func _on_blockages_cleared(car: ArcadeCar) -> void:
	car.set_work_pose(0.0)
	completed = true


func _advance_relay(delta: float, car: ArcadeCar) -> void:
	match relay_step:
		RelayStep.STOW:
			detail = "Soil caught in the hopper"
		RelayStep.STOWING:
			_phase_time = move_toward(_phase_time, 0.0, delta / 0.7)
			car.set_work_pose(_phase_time, _swing * _phase_time, _phase_time)
			if _phase_time == 0.0:
				park_lock = false
				relay_step = RelayStep.HANDOFF
				set_target(bays[0], "Stop at the drain and take the waiting truck", "HAND OVER")
		RelayStep.HANDOFF:
			detail = "Return to the drain and stop" if not _near(bays[0], car, 4.5) else "Excavator parked at the drain"
		RelayStep.LOAD:
			detail = "Stop inside the loading bay"
		RelayStep.DELIVER:
			detail = "Park all four wheels inside the delivery lines"


func _operate_relay(car: ArcadeCar) -> void:
	match relay_step:
		RelayStep.STOW:
			relay_step = RelayStep.STOWING
			_phase_time = 1.0
			action_label = ""
			detail = "Bucket retracting"
		RelayStep.HANDOFF:
			if car.speed_kph < 1.0 and _near(bays[0], car, 4.5):
				relay_step = RelayStep.LOAD
				stage = 1
				work_text = "Box Truck · collect the soil"
				set_target(bays[1], "Load the soil from the hopper", "LOAD SOIL")
				handoff_requested.emit()
				return
			quality += 1
		RelayStep.LOAD, RelayStep.DELIVER:
			var bay := bays[1 if relay_step == RelayStep.LOAD else 2]
			if car.speed_kph >= 1.0:
				quality += 1
				return
			for wheel in car._wheels:
				var point := bay.to_local(wheel.global_position)
				if absf(point.x) > 2.6 or absf(point.z) > 4.0:
					quality += 1
					return
			play_tool("soil_tipping", 142, 61, 0.46, 0.89)
			if relay_step == RelayStep.LOAD:
				_bins[0].hide()
				_load.reparent(car)
				_load.position = Vector3(0, 0.5, 1.0)
				_load.show()
				relay_step = RelayStep.DELIVER
				work_text = "Box Truck · soil aboard"
				drive_factor = 0.74
				set_target(bays[2], "Deliver the soil inside the outlined bay", "UNLOAD SOIL")
			else:
				_load.reparent(bay)
				_load.position = Vector3(1.8, 0.3, 2.0)
				work_done = 2
				completed = true
		RelayStep.STOWING:
			quality += 1


func _near(station: Node3D, car: ArcadeCar, metres: float) -> bool:
	return (station.global_position - car.global_position).slide(Vector3.UP).length_squared() <= metres * metres


func _digger_ready(car: ArcadeCar) -> bool:
	var bay := bays[stage]
	var offset := (car.work_tip_world() - _pieces[stage].global_position).slide(Vector3.UP)
	return car.speed_kph <= PARK_SPEED and offset.length_squared() <= 1.44 and car.global_basis.z.dot(bay.global_basis.z) > 0.93


func _over_bin(car: ArcadeCar) -> bool:
	var point := _bins[stage].get_parent_node_3d().to_local(car.work_tip_world())
	return absf(point.x) < 1.25 and absf(point.z) < 1.25


func _operate_forks(car: ArcadeCar) -> void:
	if car.speed_kph > PARK_SPEED:
		return
	if _placed:
		return
	if _load == null:
		var bay := bays[stage * 2]
		var offset := _pieces[stage].to_local(car.work_tip_world())
		if absf(offset.x) > 0.83 or absf(offset.z) > 1.2 or car.global_basis.z.dot(bay.global_basis.z) < 0.91:
			return
		_load = _pieces[stage]
		_fork_height = 0.12
		car.set_work_pose(_fork_height)
		drive_factor = 0.72
		set_target(bays[stage * 2 + 1], "Carry %s to its %s shelf" % [["A","B"][stage], ["low","high"][stage]], "LIFT FORKS")
		play_tool("fork_pickup", 198, 362, 0.23, 0.10)
		return
	var rack := _at_rack(car)
	if _bad_rack >= 0:
		if rack == _bad_rack:
			_bad_rack = -1
			_fork_height = 0.12
			set_target(bays[stage * 2 + 1], "Reposition the pallet on the marked shelf", "LIFT FORKS")
			play_tool("fork_pickup", 198, 362, 0.23, 0.10)
		return
	if rack < 0:
		detail = "Line up at a rack to use the lift"
		return
	if not _lifting:
		_lifting = true
		park_lock = true
		_phase_time = 0.0
		objective = "Set the pallet down when the forks reach the marked shelf"
		action_label = "SET DOWN"
		play_tool("fork_lift_motor", 232, 302, 0.25, 0.09, true)
		return
	var correct_level := absf(_fork_height - [0.24,0.87][stage]) <= 0.14
	stop_tool()
	play_tool("pallet_landing", 99, 39, 0.19, 0.60)
	if rack != stage or not correct_level:
		quality += 1.0
		_lifting = false
		park_lock = false
		_bad_rack = rack
		var shelf := bays[rack * 2 + 1]
		var level := 0 if _fork_height < 0.55 else 1
		_load.global_transform = shelf.global_transform.translated_local(WORKS_SCENERY.RACK_DECKS[level])
		set_target(shelf, "Retrieve the misplaced pallet", "RE-FORK")
		return
	_lifting = false
	_placed = true
	park_lock = false
	var shelf := bays[stage * 2 + 1]
	_load.global_transform = shelf.global_transform.translated_local(WORKS_SCENERY.RACK_DECKS[stage])
	_withdraw_from = shelf.to_local(car.global_position)
	play_tool("pallet_seated", 139, 62, 0.27, 0.50)
	action_label = ""
	objective = "Select reverse and back the forks clear of the pallet"


func _at_rack(car: ArcadeCar) -> int:
	for i in 2:
		var bay := bays[i * 2 + 1]
		var tip := bay.to_local(car.work_tip_world())
		if absf(tip.x) < 0.98 and tip.z > -3.35 and tip.z < -0.8 and car.global_basis.z.dot(bay.global_basis.z) > 0.9:
			return i
	return -1


func _advance_forks(delta: float, car: ArcadeCar) -> void:
	if _load == null:
		detail = "Stop facing the marked pallet"
		return
	if _bad_rack >= 0:
		detail = "Return to the misplaced pallet and pick it up"
		return
	if _lifting:
		_phase_time += delta
		_fork_height = 0.5 - 0.48 * cos(_phase_time * 1.55)
		detail = "Fork height %d%% · target %d%%" % [roundi(_fork_height * 100), [24, 87][stage]]
	elif _placed:
		var local := bays[stage * 2 + 1].to_local(car.global_position)
		detail = "Back out %.1f m" % maxf(0.0, 2.6 - (local.z - _withdraw_from.z))
		if local.z - _withdraw_from.z >= 2.6:
			_placed = false
			_load = null
			drive_factor = 1.0
			car.set_work_pose(0.0)
			stage += 1
			work_done += 1
			completed = stage == 2
			_show_work()
		return
	else:
		detail = "Stop facing the labelled shelf to raise the forks"
	car.set_work_pose(_fork_height)
	_load.global_basis = car.global_basis
	_load.global_position = car.work_tip_world()


func _seed_target() -> void:
	action_label = "LIFT DRILL" if _drill_down else "LOWER DRILL"
	if work_done == _furrows.size() * _furrow_length:
		objective = "Lift the drill to finish the field"
		return
	for row in _furrows:
		for i in _furrow_length:
			var col := _furrow_length - 1 - i if row == 1 else i
			if not _seeds.has(Vector2i(row, col)):
				objective = "Sow furrow %d · lift before turning" % (row + 1)
				target_position = bays[0].to_global(Vector3((row - 1) * 4, 0, -2 * col))
				return


func _advance_drill(delta: float, car: ArcadeCar) -> void:
	var plot := bays[0]
	var tip := plot.to_local(car.work_tip_world())
	var row := roundi(tip.x / 4.0) + 1
	var col := roundi(-tip.z / 2.0)
	var in_row := row in _furrows and col >= 0 and col < _furrow_length and absf(tip.x - (row - 1) * 4.0) <= 1.22
	detail = "Drill on furrow %d" % (row + 1) if in_row else "Headland · lift drill"
	if not _drill_down or car.speed_kph < 0.5:
		return
	_sound_due -= delta
	if _sound_due <= 0.0:
		play_tool("seed_meter", 477, 173, 0.09, 0.48)
		_sound_due = 0.27
	if in_row:
		var cell := Vector2i(row, col)
		if not _seeds.has(cell):
			_seeds[cell] = true
			_props.seed_mark(plot, Vector3((row - 1) * 4, 0, -2 * col), false)
			work_done += 1
			stage = work_done / _furrow_length
			_show_work()
	else:
		var cell := Vector2i(roundi(tip.x * 0.5), roundi(tip.z * 0.5))
		if not _outside_seeds.has(cell):
			_outside_seeds[cell] = true
			_props.seed_mark(plot, Vector3(cell.x * 2, 0, cell.y * 2), true)
			quality += 1.0


func _advance_link(delta: float, car: ArcadeCar) -> void:
	var bay := bays[stage]
	if not _near(bay, car, 5.5):
		detail = "Drive onto the relay pad"
		return
	var alignment := clampf(car.global_basis.z.dot(bay.global_basis.z), -1.0, 1.0)
	var strength := clampf((alignment - 0.25) / 0.75, 0.0, 1.0)
	var clear := alignment >= 0.953
	_sound_due -= delta
	if _sound_due <= 0.0 and _link_seconds < _segment_seconds:
		var band := roundi(strength * 6.0)
		play_tool("link_tone_%d" % band, 290 + band * 95, 290 + band * 95, 0.085, 0.025)
		_sound_due = 0.18 + 0.66 * (1.0 - strength)
	if not park_lock:
		detail = "%d%% signal · %s" % [roundi(strength * 100.0), "ready to raise" if clear else "adjust heading"]
		return
	if _link_seconds >= _segment_seconds:
		detail = "Segment recorded · stow the dish"
	elif clear:
		_link_seconds = minf(_segment_seconds, _link_seconds + delta)
		detail = "Stable uplink · %d%% recorded" % roundi(_link_seconds / _segment_seconds * 100)
	else:
		quality += delta
		detail = "Signal lost · stow and turn toward the pad heading"


func _advance_display(delta: float, car: ArcadeCar) -> void:
	for cone in _display_cones:
		if _fallen.has(cone):
			continue
		if cone.global_basis.y.dot(Vector3.UP) < 0.72:
			_fallen[cone] = true
			quality += 1.0
		else:
			var pushed := (cone.global_position - _cone_stands[cone]).slide(Vector3.UP)
			if pushed.length_squared() > 0.36 and cone.angular_velocity.length_squared() < 9.0:
				cone.apply_torque_impulse(Vector3.UP.cross(pushed.normalized()) * 5.5)
	var bay := bays[stage]
	var previous := bay.to_local(_last_vehicle_pos)
	var current := bay.to_local(car.global_position)
	_last_vehicle_pos = car.global_position
	_sound_due -= delta
	if car.speed_kph > 1.0 and _sound_due <= 0:
		var band := clampi(int(car.speed_kph / 6.0), 0, 6)
		play_tool("track_shoe_%d" % band, 74 + 7 * band, 42 + 4 * band, 0.10, 0.73)
		_sound_due = 0.30 - band * 0.034
	if stage in PHOTO_STAGE:
		var yaw := bay.global_basis.inverse() * car.global_basis
		var half_width := absf(yaw.x.x) * 1.24 + absf(yaw.z.x) * 2.32
		var half_length := absf(yaw.x.z) * 1.24 + absf(yaw.z.z) * 2.32
		var inside := absf(current.x) + half_width <= 2.6 and absf(current.z) + half_length <= 3.9
		var aligned := yaw.z.z >= 0.94
		if not inside or not aligned or car.speed_kph > PARK_SPEED:
			_snap_seconds = 0.0
			detail = "All tracks inside · face the arrow and stop"
			return
		_snap_seconds += delta
		detail = "Hold for the photographers"
		if _snap_seconds < 0.85:
			return
		_pieces[work_done].show()
		play_tool("press_camera", 530, 110, 0.15, 0.78)
		work_done += 1
		_snap_seconds = 0.0
	else:
		detail = "Pass the gate in the forward direction"
		if previous.z <= 0 or current.z > 0:
			return
		var crossing_x := lerpf(previous.x, current.x, previous.z / (previous.z - current.z))
		if absf(crossing_x) > 2.6:
			return
	stage += 1
	completed = work_done == 2
	_show_work()
