extends "res://tests/dispatch_shift_smoke.gd"

const Roads = City.Roads
const Sites = City.Facilities
const Layout = City.CityLayout
const Mail = RacingGame.MetroMailDuty
const Excavator = RacingGame.MetroExcavatorDuty
const Sweeper = RacingGame.MetroSweeperDuty
const Bucket = RacingGame.MetroBucketDuty
const Mixer = RacingGame.MetroMixerDuty
const Surface = preload("res://scripts/metro_surface_duty.gd")
const Roller = RacingGame.MetroRollerDuty
const Plow = RacingGame.MetroSnowplowDuty
const Tractor = RacingGame.MetroTractorDuty
const Broadcast = RacingGame.MetroBroadcastDuty
const Protocol = RacingGame.VrBleProtocol
const Tank = RacingGame.MetroTankDuty
const Festival = RacingGame.MetroFestivalDuty
const CIVIC := ["mail_van", "excavator", "street_sweeper", "concrete_mixer", "road_roller",
	"snowplow", "farm_tractor", "broadcast_truck", "bucket_truck"]
const CHALLENGES := ["parade_tank", "comet_gt_v1", "rally_pickup_v1", "offroad_pickup",
	"alder_locomotive", "airfield_plane", "biplane", "twin_turboprop", "jet_airliner"]

var _city: City
var _district := ""
var _context := ""
var _completed := 0
var _taxi_runs := 0
var _gate_drives := 0
var _mold_passes := 0
var _desktop_frames := 0
var _gate_counts: Array[int] = []
var _reserved: Array[PackedVector2Array] = []


func _run() -> void:
	var storage := DirAccess.create_temp("metro-district-civic")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(3)
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	preferences.values[&"metro_rules"] = 1
	game.hud.preferences_applied.emit(preferences)
	game.set_physics_process(false)
	game.set_process(false)
	RenderingServer.render_loop_enabled = false
	for site in Sites.outer_sites():
		if site.apron.has_area():
			_reserved.append(site.driveway)
	for curb in Sites.planned_curbs():
		if curb.kind == "bus":
			_reserved.append(curb.footprint)
	for id: String in CHALLENGES + CIVIC:
		game._set_road_selection(RacingGame.VEHICLE_IDS.find(id), DrivingHud.Destination.METRO_CITY)
		_city = game.track
		await _frames(2)
		_context = id
		game._metro_order = RacingGame.MetroOrder.AUTOMATIC
		game._enter_grid()
		_tap(game.hud._drive_button)
		if id in CHALLENGES:
			game._vr_vehicle = game.vehicle_index
			_check(game.running and game.free_drive and game.duty == null and game._vr_job() == null and not game.hud._duty_panel.visible
				and _city.nav_target_name.is_empty(), "Drive leaves the challenge off")
		else:
			_check(game.free_drive and game.duty.get_script() == RacingGame.METRO_JOBS[id], "Drive assigns civic work")
		for ordinal in Sites.DISTRICTS.size():
			_district = Sites.DISTRICTS.keys()[ordinal]
			await _exercise(id, ordinal + 1)
		print(id, " cumulative orders=", _completed, " failures=", failures)
		if id == "mail_van":
			var first := _rotation(1)
			var second := _rotation(2)
			_check(first.districts == second.districts and first.variants != second.variants,
				"Changing the variant seed leaves the district shuffle intact")
	_context = "Coverage"
	_check(_completed == 144 and _taxi_runs == 32 and _gate_drives == 64, "All eight districts × 18 vehicles and 64 gate drives")
	_check(_mold_passes > 0, "Scheduled traffic passed an active mold")
	_check(_gate_counts.size() == 4, "Three, four, five and six gates were played")
	RenderingServer.render_loop_enabled = true
	if DisplayServer.get_name() != "headless":
		_check(_desktop_frames == 144, "All vehicles were framed in the desktop renderer")
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro district civic: %d orders, %d gate drives, %d aircraft runs, %d mold passes, %d desktop frames, %d checks, %d failures" % [
		_completed, _gate_drives, _taxi_runs, _mold_passes, _desktop_frames, checks, failures])
	quit(int(failures > 0))


func _check(condition: bool, message: String) -> bool:
	return super._check(condition, _context + " " + message)


func _begin(order_seed: int) -> void:
	game._metro_order = RacingGame.MetroOrder.PRIMARY
	game._shift_random.seed = order_seed
	game._prepare_attempt()
	game.start_run()


func _exercise(id: String, ordinal: int) -> void:
	var seed_value := (ordinal << 32) | ordinal
	_context = "%s %s seed=%d" % [_district, id, seed_value]
	_begin(seed_value)
	var order := game.duty
	var car := game.car
	var spawn := car.global_transform
	var balance := game.metro_wallet.balance
	if not _check(order.district == _district and _local(spawn.origin) and _local(order.target_position)
		and not game.free_drive and game.hud._duty_panel.is_visible_in_tree(), "Garage spawn and first target are local"):
		return
	_check(absf(spawn.origin.y - Roads.ground_height(_xz(spawn.origin)) - 0.76) < 0.15, "Spawn height follows the road")
	_gps()
	_check(_city.guidance._destination.visible and _city.guidance._path.size() >= 2, "First route is visible")
	if DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = true
		game._update_camera(1.0)
		await RenderingServer.frame_post_draw
		_check(game.camera.is_current() and game.camera.is_position_in_frustum(order.target_position), "Desktop camera shows first target")
		_desktop_frames += 1
		RenderingServer.render_loop_enabled = false
	await _frames(18)
	_check(car.grounded and car.damage == 0.0, "Spawn settles on the road without damage")
	car.set_controls(0, -1, 0)
	await _frames(32)
	_check(car.reverse_gear and (car.global_position - spawn.origin).dot(spawn.basis.z) > 0.10
		and order.work_done == 0 and car.damage == 0.0, "Can physically reverse and retry")
	car.set_controls(0, 0, 0)
	_place(spawn.translated(Vector3.DOWN * 0.76))
	if order is Mail:
		_mail(order)
	elif order is Excavator:
		_dig(order)
	elif order is Sweeper:
		_sweep(order)
	elif order is Bucket:
		_lamps(order)
	elif order is Mixer:
		_pour(order)
	elif order is Surface:
		await _surface(order)
	elif order is Broadcast:
		_record(order)
	elif order is Tank:
		_balloons(order)
	elif order is Festival:
		_lights(order)
	if not _check(order.completed and _local(car.global_position) and game._shift_jobs_completed == 1
		and game.metro_wallet.balance == balance + 8 and _city.nav_target_name.is_empty(), "One local handover paid $8"):
		return
	_completed += 1
	var wait := game._shift_wait
	var finish := car.global_transform
	var children := order.find_children("*", "", true, false)
	game._operate()
	_step(wait - 0.05)
	_check(wait >= 3.0 and wait <= 6.0 and game.duty == order and game.metro_wallet.balance == balance + 8, "No early order or extra pay")
	_step(0.06)
	_check(game.duty != order and game.duty.get_script() == order.get_script() and game.duty.district != _district
		and game.duty.shift_seed % 4 != order.shift_seed % 4 and game.car == car and car.global_transform.is_equal_approx(finish)
		and game.metro_wallet.balance == balance + 8 and not _city.nav_target_name.is_empty(), "New district and variant, same vehicle and pose")
	await process_frame
	_check(not is_instance_valid(order) and children.all(func(node): return not is_instance_valid(node)), "Prior work objects freed")
	if id in CHALLENGES and id != "parade_tank":
		await _drive_gates(seed_value)
	elif id == "mail_van":
		await _drive_mail(seed_value)


func _rotation(variant_seed: int) -> Dictionary:
	_context = "Mail rotation"
	_begin((5 << 32) | variant_seed)
	var districts: Array[String] = []
	var variants: Array[int] = []
	for round_index in 2:
		var remaining := Sites.DISTRICTS.keys()
		remaining.append("")
		for index in 9:
			var order := game.duty as Mail
			_district = order.district
			var variant := order.shift_seed % Mail.VARIANTS.size()
			_check(_district in remaining and (districts.is_empty() or districts[-1] != _district), "District drawn without replacement")
			var start := variants.size() - variants.size() % Mail.VARIANTS.size()
			_check(variant not in variants.slice(start) and (variants.is_empty() or variant != variants[-1]), "Independent variant rotation")
			remaining.erase(_district)
			variants.append(variant)
			districts.append(_district)
			for bay in order._bays:
				_place(bay.global_transform, false)
				game._operate()
				_step(0.8)
			_check(order.completed and game._shift_jobs_completed == districts.size(), "Completes every bag entry including the inner city")
			_step(game._shift_wait + 0.01)
		_check(remaining.is_empty(), "All nine work areas served")
	return {"districts": districts, "variants": variants}


func _step(seconds: float, throttle := 0.0, brake := 0.0) -> void:
	game.controls.throttle = throttle
	game.controls.brake = brake
	game._physics_process(seconds)


func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _local(at: Vector3) -> bool:
	return Roads.district_at(_xz(at)) == _district


func _gps() -> void:
	var goal := _xz(game.duty.target_position)
	var route := _city.step_navigation(game.car.global_position, -game.car.global_basis.z, 0.3)
	_check(_city.nav_target_pos.is_equal_approx(goal) and not route.target_name.is_empty() and route.enabled
		and _local(game.duty.target_position) and _city.guidance._destination.global_position.is_equal_approx(
			Vector3(goal.x, Roads.ground_height(goal), goal.y)), "Local GPS target and scenery marker agree at %s" % goal)


func _place(pose: Transform3D, local := true) -> void:
	var car := game.car
	car.global_transform = pose.translated(Vector3.UP * 0.675)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.speed_kph = 0.0
	car.grounded = true
	if local:
		_check(_local(pose.origin) and absf(pose.origin.y - Roads.ground_height(_xz(pose.origin))) < 0.25, "Work surface stays local at %s" % pose.origin)
		for body in car.get_children():
			if body is CollisionShape3D:
				_clear(body.global_transform, body.shape, "vehicle")


func _clear(pose: Transform3D, shape: Shape3D, label: String) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = pose
	query.exclude = [game.car.get_rid()]
	var blocked := []
	for hit in _city.get_world_3d().direct_space_state.intersect_shape(query):
		if hit.collider is StaticBody3D and not hit.collider.is_in_group(&"driving_terrain"):
			blocked.append(hit.collider.get_path())
	_check(blocked.is_empty(), "%s clearance at %s: %s" % [label, pose.origin, blocked])


func _clear_box(pose: Transform3D, size: Vector3, label: String) -> void:
	var footprint := Sites.polygon(pose, Rect2(-_xz(size) * 0.5, _xz(size)))
	var open := _reserved.all(func(zone: PackedVector2Array): return Geometry2D.intersect_polygons(footprint, zone).is_empty())
	_check(open, "%s leaves bus stops and driveways clear at %s" % [label, pose.origin])
	var box := BoxShape3D.new()
	box.size = size
	_clear(pose.translated(Vector3.UP * (size.y * 0.5 + 0.15)), box, label)


func _detour() -> void:
	var car := game.car
	var order := game.duty
	var parked := car.global_transform
	var progress := [order.stage, order.work_done, order.quality, game.metro_wallet.balance]
	var target := _city.nav_target_pos
	var label := _city.nav_target_name
	var wall := _city.get_node("RepairStations/WestEnd/BackWall") as StaticBody3D
	car.resolve_free_drive_impact(car.mass * (4.0 + car.mass * 0.0009 + 0.4 * ArcadeCar.CRUSH_SPEED_RANGE), wall, Vector3.FORWARD)
	game.toggle_pause()
	_step(1.0)
	_check(not game.running and car.freeze and not order.can_process(), "Pause suspends work")
	game.toggle_pause()
	game._toggle_metro_repair_navigation()
	_check(_city.repair_navigation_active and _city.nav_target_pos != target, "Detour to repair")
	game._toggle_metro_repair_navigation()
	_check(not _city.repair_navigation_active and _city.nav_target_pos == target and _city.nav_target_name == label, "Cancel restores original GPS")
	game._toggle_metro_repair_navigation()
	if not _city.repair_navigation_active:
		return
	_place(_city._repair_destination.bay_pose, false)
	game._operate()
	_check(car.freeze and game._repair_remaining > 0, "Repair accepted at routed shop")
	game._operate()
	_check(not car.freeze and car.damage > 0 and game._repair_remaining == 0, "Cancel repair without losing progress")
	game._operate()
	_step(RacingGame.REPAIR_SECONDS + 0.1)
	_check(game.duty == order and car.damage == 0 and not _city.repair_navigation_active and _city.nav_target_pos == target
		and _city.nav_target_name == label and progress == [order.stage, order.work_done, order.quality, game.metro_wallet.balance],
		"Repair preserves order, work and payout")
	_place(parked.translated(Vector3.DOWN * 0.675))


func _mail(order: Mail) -> void:
	var first := order._active
	_key(KEY_L)
	_check(order._active != first and _city.nav_target_pos == _xz(order._bays[order._active].global_position), "L cycles GPS")
	var hub := order.facility("transit")
	var door: Vector3 = hub.pose * hub.anchors.side_door
	_check(order._boxes.size() == 3 and order._boxes[2].global_position.distance_to(door) < 3.0, "Third box beside terminal side door")
	var queue: Array[Vector2] = []
	for stop in _city.guidance._bus_visuals.values():
		for person in stop.queue:
			queue.append(_xz(person.node.global_position))
	for poi in Roads.taxi_poi_anchors():
		queue.append(_city.guidance._taxi_curb(poi))
	for i in 2:
		var poi := Roads.taxi_poi_by_id(_district.to_snake_case() + ("_taxi_a" if i == 0 else "_taxi_b"))
		var box := _xz(order._boxes[i].global_position)
		_check(poi.district == _district and box.distance_to(poi.curb_pos) < 10.0, "Street box at " + poi.name)
	for index: int in [first, 2, 1 - first]:
		var box := order._boxes[index]
		var bay := order._bays[index]
		_place(bay.global_transform)
		var size := Vector3(4, 2, 8) if index == 2 else Vector3(6, 2, 8)
		_clear_box(bay.global_transform, size, "mail bay")
		_clear_box(box.global_transform, Vector3(1.35, 2.6, 1.04), "mailbox")
		var from := _xz(game.car.work_tip_world())
		var to := _xz(box.to_global(Mail.SLOT))
		_check(queue.all(func(p: Vector2): return p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, to)) > 1.5),
			"Throw clears bus queues and taxi hailers")
		var before := box.get_child_count()
		var done := order.work_done
		game._operate()
		_gps()
		game._operate()
		_step(0.7)
		var flag := box.get_child(-1) as MeshInstance3D
		_check(order.work_done == done + 1 and not bay.visible and box.get_child_count() > before
			and flag.position.y > 2.4 and flag.visible, "Any-order delivery raises the flag once")
		if done == 0:
			game._operate()
			_check(order._card == null, "A delivered mailbox rejects repeat work")
			_detour()


func _drive_mail(order_seed: int) -> void:
	_begin(order_seed)
	var order := game.duty as Mail
	for bay in order._bays:
		var pos := _xz(bay.global_position)
		var direction: Vector2 = Roads.distance_to_roads(pos).tangent
		var approach := Roads.road_pose(pos - direction * 14.0, direction, 1.5)
		game.car.reset_to(approach.translated(Vector3.UP * 0.76))
		await _frames(25)
		var before := order.work_done
		for tick in 180:
			order.vr_auto_work(game.car)
			_step(1.0 / 60.0, 1.0)
			game.car.set_controls(0, 1, 0, 1)
			if order.work_done > before:
				break
			await process_frame
		_check(order.work_done == before + 1 and game.car.speed_kph > 1.0 and game.car.damage == 0.0,
			"Moving delivery clears the approach at %s" % pos)
	_check(order.completed, "All three drive-through deliveries succeed")


func _dig(order: Excavator) -> void:
	var swings := []
	_check(order.bays.size() == 2, "Two trenches")
	for i in order.bays.size():
		var bay := order.bays[i]
		_gps()
		_clear_box(bay.global_transform, Vector3(6.2, 1.4, 7.8), "trench")
		_clear_box(order._bins[i].get_parent_node_3d().global_transform, Vector3(2.2, 1.2, 2.2), "hopper")
		_place(bay.global_transform.rotated_local(Vector3.UP, PI))
		game._operate()
		_check(not order.locked and bay.get_node("WorkDirection/Arrow").visible, "Rejects wrong direction")
		_place(bay.global_transform)
		game._operate()
		_step(0.81)
		if i == 0:
			game._operate()
			_step(0.6)
			_check(order.quality == 1 and order._spill.visible and order._pieces[0].visible and order.work_done == 0,
				"Spilled soil stays local for another dig")
			_check(absf(order._spill.global_position.y - bay.global_position.y - 0.22) < 0.01, "Spill lands on the work surface")
			game._operate()
			_step(0.81)
		_check(order._load.visible and not order._pieces[i].visible and order._spill == null, "Dig lifts soil")
		_gps()
		var right := order._swing_target < 0.0
		swings.append(right)
		_step(2.0, float(right), float(not right))
		game._operate()
		_step(0.6)
		_check(order.work_done == i + 1 and order._bins[i].visible, "Tip into indicated hopper")
		if i == 0:
			_detour()
	_check(swings.has(true) and swings.has(false) and order.locked and not order.completed, "Both hopper sides used before stowing")
	game._operate()
	_step(0.71)
	_check(not order.locked and not order.completed, "Stowing releases vehicle for handover")
	game._operate()


func _brush_at(patch: Node3D) -> void:
	var car := game.car
	var offset := car.to_local(car.work_tip_world())
	_place(patch.global_transform.translated_local(Vector3(-offset.x, -patch.position.y, -offset.z)))
	_step(0.05)


func _sweep(order: Sweeper) -> void:
	_check(order._work_bays.size() == 2 and order._litter.size() == 16, "Two curb strips")
	for bay: Node3D in order._work_bays.values():
		var road := Roads.distance_to_roads(_xz(bay.global_position))
		var lateral: Vector2 = _xz(bay.global_position) - road.closest_point
		_check(lateral.dot(_xz(bay.global_basis.x)) > 6 and road.dist_asphalt < 0 and road.dist_asphalt > -1.5, "Right curb is reachable")
		_clear_box(bay.global_transform, Vector3(1.1, 1.2, 12.2), "curb")
	var first := order._litter[0]
	var last := order._litter[7]
	var street: Dictionary = Layout.WORK_STREETS[_district]
	var direction := _xz(-first.global_basis.z)
	var stop := {"edge_id": street.edge, "dist_m": street.bays[order.stage], "dir": direction, "pos": _xz(first.global_position)}
	var loop := Roads.compute_bus_route(_xz(last.global_position) + direction * 8.0, direction, stop)
	_check(loop.valid and loop.distance_m > 30.0, "Legal return loop to missed curb")
	game._operate()
	_brush_at(order._litter[8])
	_check(order.work_done == 0 and order._crossing_elapsed < 0.0, "Driving past early cannot skip the crossing")
	for i in range(1, 8):
		_brush_at(order._litter[i])
	_check(first.visible and not last.visible and order.work_done == 7 and order.target_position == first.global_position, "GPS returns to missed litter")
	_brush_at(first)
	game._operate()
	_check(order.work_done == 8 and not order._brush_down, "Backtracking clears first curb")
	_detour()
	_gps()
	var approach := order._crossing.global_transform.translated_local(Vector3(3, 0, 16))
	_place(approach)
	_step(0.1)
	var person: Node3D = order._walkers[0].node
	var start := person.global_position
	_step(2.0)
	_check(order._paused and order._crossing_sign.visible and person.global_position.distance_to(start) > 0.5, "Pedestrians move while brush is raised")
	game._operate()
	_brush_at(order._litter[8])
	_check(order.work_done == 8 and order._pause_entries == 1, "No work through a crossing pedestrian")
	game._operate()
	_place(approach)
	_step(11.0)
	_check(not order._paused and person.position.x < 0 and not order._brush_down, "Brush stays up until walkers finish")
	game._operate()
	for i in range(8, 16):
		_brush_at(order._litter[i])


func _lamps(order: Bucket) -> void:
	_check(_city.bucket_lamps.size() == 18 and order.site.lamps.size() == 2 and game.camera.environment != null
		and game._sun.light_energy < 0.35, "Two local faults at dusk, all 18 fixtures registered")
	for i in order.site.bays.size():
		var lamp := order.site.lamps[i]
		var material := lamp.material_override as StandardMaterial3D
		var glow := lamp.get_node("Glow") as OmniLight3D
		var bay := order.site.bays[i]
		_clear_box(bay.global_transform, Vector3(4.8, 2.8, 10.4), "lamp bay")
		_check(lamp in _city.bucket_lamps and _local(lamp.global_position) and lamp.global_position.distance_to(bay.global_position) < 5.5
			and not material.emission_enabled and not glow.visible, "Actual scenery lamp is dark above the bay")
		_gps()
		_place(bay.global_transform)
		game._operate()
		for tick in 90:
			_step(1.0 / 30.0, 1.0)
			if absf(game.car.work_tip_world().y - lamp.global_position.y) < 0.01:
				break
		_check(order.locked and absf(game.car.work_tip_world().y - lamp.global_position.y) < 0.1, "Bucket stops at lens height")
		game._operate()
		_check(order.work_done == i + 1 and material.emission_enabled and glow.is_visible_in_tree()
			and glow.global_position.distance_to(lamp.global_position) <= 0.12 and order.locked, "Same street fixture and glow relit")
		game._operate()
		_check(not order.locked, "Bucket stowed")
		if i == 0:
			_detour()


func _cart_clear(order: Mixer) -> void:
	var pose := order._cart.global_transform
	_clear_box(pose, Vector3(4.7, 0.6, 1.55), "mold")
	var nearest := INF
	var center := _xz(pose.origin)
	for route in Layout.traffic_loops():
		var path: PackedVector2Array = route.points
		for i in path.size():
			nearest = minf(nearest, center.distance_to(Geometry2D.get_closest_point_to_segment(center, path[i - 1], path[i])))
	_check(nearest > 3.7, "Moving mold clears the swept lane of queued traffic by %.2f m" % nearest)


func _passing_cars(cart: Node3D) -> void:
	var actors := _city.actors
	var focus := cart.global_position
	var bounds := cart.global_transform * AABB(Vector3(-2.35, 0, -0.8), Vector3(4.7, 0.6, 1.6))
	var passed := {}
	var overlaps := 0
	actors.refresh_traffic(focus)
	for tick in 900:
		actors.step_city(1.0 / 30.0, focus)
		for driver in actors.traffic_cars:
			if driver.pos.distance_to(focus) < 15.0:
				passed[driver.slot] = true
				if bounds.intersects(driver.body.global_transform * actors._models[driver.kind].bounds):
					overlaps += 1
	_mold_passes += passed.size()
	_check(overlaps == 0, "No scheduled driver enters the mold")


func _pour(order: Mixer) -> void:
	var goals := []
	for i in 2:
		_gps()
		_place(order._bay.global_transform)
		_cart_clear(order)
		var goal := order._goal
		goals.append(goal)
		game._operate()
		for j in 4:
			_step(0.1)
			_cart_clear(order)
		_step(goal * 0.05 - 0.41)
		game._operate()
		_check(order.locked and order._stream.visible and order.action_label.is_empty(), "Cannot stop before %d%%" % goal)
		_step(0.011)
		_check(order.action_label == "STOP POUR" and order._sign.text == "%d%%" % goal
			and order._stream.scale.y < 3.0, "Green line at %d%%" % goal)
		_passing_cars(order._cart)
		game._operate()
		_step(0.2)
		_cart_clear(order)
		_step(0.21)
		_check(order.work_done == i + 1 and order.quality == 0, "Manual stop and cart returned")
		if i == 0:
			_detour()
	_check(55 in goals and 65 in goals, "Both pour levels used")


func _surface(order: Surface) -> void:
	var patches := order._pending.duplicate()
	var strips := order._strips.keys()
	for bay: Node3D in strips:
		_clear_box(bay.global_transform, Vector3(9, 1, order._strips[bay].y - 2), "work strip")
		if order is Tractor:
			_clear_box(bay.global_transform, Vector3(4, 3, 26), "bed approach and exit")
			_check(strips.size() == 2 and (_district != "South Gardens" or (is_zero_approx(bay.global_position.y - 0.012)
				and not Layout.GARDENS.has_point(_xz(bay.global_position)))), "Two flat drivable beds clear of terraces")
	_place(patches[0].global_transform)
	_step(0.02)
	_check(order.work_done == 0, "Raised tool leaves work untouched")
	game._operate()
	var first_color: Color
	for i in patches.size():
		var patch: Node3D = patches[i]
		var strip := patch.get_parent_node_3d()
		if i == (4 if order is Tractor else 1):
			game._operate()
			_detour()
			game._operate()
		_gps()
		_place(patch.global_transform)
		var before := strip.get_child_count()
		game.car.speed_kph = 35.01 if i == 1 else 35.0
		_step(0.02)
		_check(order.work_done == i + 1, "Tool treats patch %d once" % i)
		if order is Roller:
			_check(not patch.visible and strip.get_child_count() == before + int(i != 1), "35 km/h gets white line, 35.01 does not")
			if i != 1:
				var line := strip.get_child(-1) as MeshInstance3D
				_check(line.material_override.albedo_color == Color.WHITE, "White dash is visible")
		elif order is Tractor:
			var petal := patch.get_child(-1).get_child(-2) as MeshInstance3D
			if i == 0:
				first_color = petal.material_override.albedo_color
			elif i >= 4:
				_check(petal.material_override.albedo_color != first_color, "Lifting changes flower color")
	if order is Roller:
		_check(order.quality == 1 and order.completed, "Only one speeding fault")
	if order is Plow:
		_check(not order.completed and order.action_label == "LIFT / TEST", "Shuttle waits for blade lift")
		game._operate()
		await _frames(24)
		var shuttle: Node3D = order._shuttle
		_check(shuttle.position.z == 32.0, "Shuttle begins before the first snow patch")
		_step(0.35)
		for tick in 64:
			_step(2.05 / 64.0)
			_clear_box(shuttle.global_transform, Vector3(1.92, 1.9, 3.25), "shuttle")
			_check(_local(shuttle.global_position) and absf(shuttle.position.z - (31.0 - tick)) < 0.01, "Shuttle drives the cleared lane")
		if not order.completed:
			_step(0.01)
		_check(order.completed and shuttle.position.z == -32.0, "Shuttle reaches far end")


func _record(order: Broadcast) -> void:
	var venues := []
	for i in 2:
		_gps()
		venues.append(_city.nav_target_name)
		var site := order.facility("transit" if _city.nav_target_name == _district + " Terminal" else "warehouse")
		var facility := _city.get_node("DistrictFacilities/" + site.id) as Node3D
		_check(site.name == _city.nav_target_name and facility.is_visible_in_tree()
			and Geometry2D.is_point_in_polygon(_xz(order.target_position), site.footprint), "Local terminal or warehouse is the venue")
		_place(order._bay.global_transform)
		_clear_box(order._bay.global_transform, Vector3(16, 3, 12), "broadcast bay")
		game._operate()
		var right := order._direction > 0
		_step(0.4, float(not right), float(right))
		_check(order.locked and order._signal == 0, "Wrong direction cannot tune")
		_step(0.01)
		if _district == "West End":
			_controller_clip(order, Protocol.ACCELERATOR_HELD if right else Protocol.BRAKE_HELD)
		else:
			_keyboard_clip(order, KEY_W if right else KEY_SPACE)
		_check(order.work_done == i + 1 and not order.locked, "Release records clip and stows dish")
		if i == 0:
			_detour()
	_check(venues[0] != venues[1], "Two distinct venues")


func _keyboard_pedal(key: Key, held: bool, seconds: float) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	game._sample_road_controls(seconds)
	game._physics_process(seconds)


func _keyboard_clip(order: Broadcast, pedal: Key) -> void:
	_keyboard_pedal(pedal, true, 1.7)
	_check(order._signal == 1 and order.detail == "Release pedals" and order._live == 0, "Signal locks with pedal held")
	_keyboard_pedal(KEY_S, true, 1.7)
	_check(Input.is_action_pressed("reverse") and Input.is_action_pressed("accelerate" if pedal == KEY_W else "brake")
		and order.locked and order._live == 0, "Simultaneous pedals cannot start recording")
	_keyboard_pedal(pedal, false, 1.7)
	_check(order.locked and order._live == 0, "Reverse alone keeps recording paused")
	_keyboard_pedal(KEY_S, false, 0.7)
	_check(order._waves[0].visible and order.locked and is_equal_approx(order._live, 0.7), "Recording starts on release")
	_keyboard_pedal(KEY_W, true, 1.7)
	_check(order.locked and is_equal_approx(order._live, 0.7), "Reapplying a pedal pauses the same clip")
	_keyboard_pedal(KEY_W, false, 0.9)


func _controller_clip(order: Broadcast, pedal: int) -> void:
	var host := game.vr_ble_host
	host.start("WTFC-0006")
	host.set_connected(true)
	game.vr_drive = RacingGame.VrDrive.new(game.car, _city, host, false)
	var packet := Protocol.ControlInput.new()
	packet.flags = Protocol.FLIGHT_INPUT_ENABLED | Protocol.TILT_CALIBRATED
	packet.buttons = pedal
	packet.throttle = 32767 if pedal == Protocol.ACCELERATOR_HELD else 0
	packet.brake = 32767 if pedal == Protocol.BRAKE_HELD else 0
	for tick in 315:
		if tick == 215:
			_check(order.locked and order._signal == 1 and order._live == 0 and order.detail == "Release pedals"
				and game._vr_interaction() == Protocol.Interaction.TOOL, "215 held controller packets cannot record")
			packet.throttle = 0
			packet.brake = 0
		if tick == 220:
			_check(order.locked and order._live == 0, "Zero axes with a held pedal button do not count as release")
			packet.buttons = 0
		if tick == 265:
			_check(order.locked and order._waves[0].visible and is_equal_approx(order._live, 0.75), "Neutral controller packets start recording")
		packet.sequence += 1
		host.receive_control(Protocol.encode_control(packet), Time.get_ticks_msec())
		game._advance_vr_shift(1.0 / 60.0)
		if tick >= 265 and not order.locked:
			break
	game.vr_drive.free()
	game.vr_drive = null
	host.stop()


func _balloons(order: Tank) -> void:
	game._operate()
	_check(not order._shell.visible, "Outside the yellow zone cannot fire")
	var zones := []
	for i in 3:
		_gps()
		var bay := order._bay
		_place(bay.global_transform)
		_clear_box(bay.global_transform, Vector3(12, 2, 22), "yellow zone")
		_check(bay.global_position not in zones and order._balloons.size() == 3 and order._balloons.all(
			func(balloon: Node3D): return balloon.visible and _local(balloon.global_position)), "Three local balloons at a fresh zone")
		zones.append(bay.global_position)
		for shot in 2:
			game._operate()
			_step(0.33)
			if order.stage == i + 1:
				break
		_check(order.work_done == (i + 1) * 3 and not order._shell.visible, "Pop whole cluster")
		if i == 0:
			_detour()


func _lights(order: Festival) -> void:
	var count := order._gates.size()
	_check(count >= 3 and count <= 6, "Three to six gates")
	if count not in _gate_counts:
		_gate_counts.append(count)
	var car := game.car
	var locomotive: bool = RacingGame.VEHICLE_IDS[game.vehicle_index] == "alder_locomotive"
	for i in count:
		_gps()
		var gate := order._gates[i]
		for side: float in [-1, 1]:
			_clear_box(gate.global_transform.translated_local(Vector3.RIGHT * 6.1 * side), Vector3(0.36, 4.2, 0.36), "gate post")
		var reverse := i == count - 1
		if reverse:
			_check(car.global_basis.z.dot(gate.global_position - car.global_position) > 8.0, "Final gate behind driver")
		if locomotive:
			var distance := 40.01 if i == 1 else 40.0
			_place(gate.global_transform.translated(Vector3.RIGHT * distance), false)
			var horn := game.audio._horn
			horn.stop()
			_key(KEY_F if i == 0 else KEY_B)
			_check(horn.playing and horn.stream == preload("res://assets/audio/rail/rail_horn_diesel.wav")
				and not order._tool_player.playing, "SIGNAL and horn play the locomotive horn alone")
			_check(order._signaled == (i != 1), "Horn range %.2f m" % distance)
		_place(gate.global_transform)
		var speed := (45.01 if i == 1 else 45.0) if car.is_aircraft else (24.99 if i == 1 else 25.0)
		car.speed_kph = 15.0 if reverse else speed
		car.linear_velocity = car.global_basis.z * (car.speed_kph / 3.6) * (1 if reverse else -1)
		_step(0.02)
		var gold: bool = i != 1 and (locomotive or car.is_aircraft or not reverse)
		_check(order.work_done == i + 1 and order._lights[i].albedo_color == (Festival.GOLD if gold else Festival.LIT),
			"Gate %d speed %.2f, gold=%s" % [i, car.speed_kph, gold])
		if i == 0:
			_detour()


func _wing_clearance(order: Festival) -> float:
	var car := game.car
	_check(car.global_position.distance_to(Layout.AIRFIELD_SPAWN) > 250.0 and _local(car.global_position), "Aircraft uses assigned district")
	var outline := car.hull_footprint()
	for collider in car.get_children():
		if collider is CollisionShape3D and collider.shape is ConvexPolygonShape3D:
			outline.append_array(collider.transform * collider.shape.points)
	var radius := 0.0
	for point in outline:
		radius = maxf(radius, _xz(point).length())
	var span := ArcadeCar.footprint_bounds(outline, Transform3D.IDENTITY).size.x
	_check(span > 7.9 and span < 11.8, "Full physical wingspan %.2f m measured" % span)
	var sweep := CylinderShape3D.new()
	sweep.radius = radius + 0.15
	sweep.height = 4.1
	var from := car.global_position
	for gate in order._gates:
		var to := gate.global_position
		var steps := ceili(from.distance_to(to))
		for sample in steps + 1:
			var at := from.lerp(to, float(sample) / steps)
			at.y = Roads.ground_height(_xz(at)) + 2.2
			_check(_local(at), "Taxi corridor stays in district")
			_clear(Transform3D(Basis.IDENTITY, at), sweep, "full yaw clearance")
		from = to
	return span


func _drive_gates(order_seed: int) -> void:
	_begin(order_seed)
	var order := game.duty as Festival
	var car := game.car
	var span := _wing_clearance(order) if car.is_aircraft else ArcadeCar.footprint_bounds(car.hull_footprint(), Transform3D.IDENTITY).size.x
	await _frames(20)
	var reversed := false
	var contact := false
	var departed := false
	var max_offset := 0.0
	for tick in 1800:
		var back := order.stage == order._gates.size() - 1
		var to := order.target_position - car.global_position
		var direction := _xz(-car.global_basis.z)
		var steer := clampf(direction.angle_to(_xz(to)) * 2.8, -1, 1) if not back else 0.0
		var throttle := -1.0 if back else clampf((34.0 - car.speed_kph) * 0.2, 0, 1)
		_step(1.0 / 60.0, throttle)
		car.set_controls(steer, throttle, 0)
		contact = contact or car.obstacle_contact
		departed = departed or not _local(car.global_position)
		reversed = reversed or (back and car.reverse_gear and car.linear_velocity.dot(car.global_basis.z) > 1.0)
		if order.completed:
			break
		if tick % 6 == 0:
			_city.update_city(car.global_position, 0.1)
		await process_frame
		var road := Roads.distance_to_roads(_xz(car.global_position))
		max_offset = maxf(max_offset, road.dist_center)
	car.set_controls(0, 0, 1)
	if _check(order.completed and reversed and not contact and not departed and car.damage == 0.0 and (not car.is_aircraft or order.quality == 0)
		and max_offset + span * 0.5 < 6.1, "Physical drive and reverse, span %.2f offset %.2f, stage %d, contact=%s damage=%.2f" % [
			span, max_offset, order.stage, contact, car.damage]):
		_gate_drives += 1
		if car.is_aircraft:
			_taxi_runs += 1
