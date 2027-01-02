extends "res://tests/dispatch_shift_smoke.gd"

const Fleet = preload("res://scripts/fleet_duty.gd")
const Ambulance = preload("res://scripts/metro_ambulance_duty.gd")
const Baggage = preload("res://scripts/metro_baggage_duty.gd")
const Fire = preload("res://scripts/metro_fire_duty.gd")
const Forklift = preload("res://scripts/metro_forklift_duty.gd")
const Lift = preload("res://scripts/metro_mobile_crane_duty.gd")
const Refuse = preload("res://scripts/metro_refuse_duty.gd")
const Tow = preload("res://scripts/metro_tow_duty.gd")
const Escort = preload("res://scripts/metro_station_escort.gd")
const Recovery = preload("res://scripts/metro_crane_recovery.gd")
const Sites = City.Facilities
const Roads = City.Roads
const Order = RacingGame.MetroOrder
const CASES := [
	["patrol_car", Order.PRIMARY, 3], ["patrol_car", Order.CRASH_RESCUE, 3],
	["ambulance", Order.PRIMARY, 3], ["ambulance", Order.CRASH_RESCUE, 3],
	["flatbed_tow", Order.PRIMARY, 2], ["mobile_crane", Order.CRANE_TOW, 3],
	["mobile_crane", Order.CRASH_RESCUE, 3], ["fire_engine", Order.PRIMARY, 3],
	["refuse_truck", Order.PRIMARY, 2], ["box_truck", Order.PRIMARY, 8],
	["box_truck", Order.PRIMARY, 3], ["box_truck", Order.PRIMARY, 23], ["box_truck", Order.PRIMARY, 2],
	["forklift", Order.PRIMARY, 1], ["mobile_crane", Order.PRIMARY, 2],
	["baggage_tug", Order.PRIMARY, 3], ["baggage_tug", Order.PRIMARY, 1],
]

var _city: City
var _context := ""
var _district := ""
var _incidents: Dictionary[String, Transform3D] = {}
var _fixed: Dictionary[Node3D, Transform3D] = {}
var _orders := 0
var _rejections: Dictionary[String, int] = {}
var _wall_contacts := 0
var _sweeps := 0
var _wreck_bounds: AABB


func _run() -> void:
	var storage := DirAccess.create_temp("metro-district-service")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(3)
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	preferences.values[&"metro_rules"] = 1
	game.hud.preferences_applied.emit(preferences)
	game._set_road_selection(RacingGame.VEHICLE_IDS.find("patrol_car"), DrivingHud.Destination.METRO_CITY)
	_city = game.track
	await _frames(2)
	game.set_physics_process(false)
	game.set_process(false)
	_late_crash(false)
	_late_crash(true)
	for site in Sites.outer_sites():
		var node := _city.get_node(("RepairStations/" if site.kind == "repair" else "DistrictFacilities/") + site.id) as Node3D
		_fixed[node] = node.global_transform
	for index in Sites.DISTRICTS.size():
		_district = Sites.DISTRICTS.keys()[index]
		for row: Array in CASES:
			await _exercise(row, index + 1)
		_nearest_services()
	_check(_orders == CASES.size() * 8 and _incidents.size() == 8, "Every branch completed in every district")
	_check(_sweeps == 24, "All three local freight approaches were swept in every district")
	print("Physical wall contacts ", _wall_contacts, ", freight approaches ", _sweeps)
	_context = "District rotation"
	var first := _rotation(1)
	var second := _rotation(2)
	_check(first.districts == second.districts and first.variants != second.variants, "Changing the variant seed preserves the district shuffle")
	for kind: String in ["police", "er", "repair", "warehouse", "transfer"]:
		_check(_rejections.get(kind, 0) >= 8, "Rejected other " + kind + " branches across all districts")
	print("Wrong station rejections ", _rejections)
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro district service: %d orders, %d checks, %d failures" % [_orders, checks, failures])
	quit(int(failures > 0))


func _check(condition: bool, message: String) -> bool:
	return super._check(condition, _context + " " + message)


func _late_crash(promote_first: bool) -> void:
	_context = "Northgate to North Heights seed=128849018883"
	game._set_road_selection(RacingGame.VEHICLE_IDS.find("ambulance"), DrivingHud.Destination.METRO_CITY)
	game._metro_order = Order.CRASH_RESCUE
	game._shift_random.seed = 128849018883
	game._prepare_attempt()
	game.start_run()
	var order := game.duty as Ambulance
	_place(order._pickup_bay.global_transform, false)
	_operate()
	_step(6.0)
	_place(order._hospital_bay.global_transform, false)
	_operate()
	_step(6.0)
	_check(order.district == "Northgate" and order.completed, "First crash reaches Northgate ER")
	var actors := _city.actors
	var focus := game.car.global_position
	game.camera.global_position = focus + Vector3.UP * 5.0
	game.camera.look_at(Vector3(-80, 12, -1065.5))
	actors.refresh_traffic(focus)
	var proxy_pose := Transform3D.IDENTITY
	for tick in 1100:
		actors.step_city(1.0 / 60.0, focus)
		for proxy in actors._proxies:
			if proxy.slot == 43 and proxy.visual.position.x >= -22.0:
				proxy_pose = proxy.visual.global_transform
				break
		if proxy_pose != Transform3D.IDENTITY:
			break
	focus = proxy_pose.origin + Vector3.RIGHT * 55.0
	if promote_first:
		actors.refresh_traffic(focus)
		_check(actors.traffic_cars.any(func(driver): return driver.slot == 43 and not driver.body.damage.collider.disabled),
			"Slot 43 already has a solid car before dispatch")
	_step(game._shift_wait + 0.01)
	var scene := game.duty.get_node("CrashSite") as Node3D
	var shapes := scene.find_children("*", "CollisionShape3D", true, false)
	var wreck := shapes[1] as CollisionShape3D
	_check(game.duty.district == "North Heights" and proxy_pose.origin.distance_to(wreck.global_position) < 2.0,
		"Slot 43 is already over the second wreck on dispatch at %s" % proxy_pose.origin)
	_check(actors._proxies.all(func(proxy): return proxy.visual.position.distance_to(wreck.global_position) > 2.0),
		"Late dispatch clears the visual overlapping the second wreck")
	actors.refresh_traffic(focus)
	var overlaps := 0
	for tick in 240:
		actors.step_city(1.0 / 60.0, focus)
		for driver in actors.traffic_cars:
			var body: CollisionShape3D = driver.body.damage.collider
			if body.disabled or body.global_position.distance_to(wreck.global_position) > 8.0:
				continue
			for collider: CollisionShape3D in shapes:
				if not collider.disabled and not Geometry2D.intersect_polygons(_footprint(body), _footprint(collider)).is_empty():
					overlaps += 1
	_check(overlaps == 0 and shapes.all(func(shape): return not shape.disabled),
		"Late dispatch protects both wrecks for 240 frames (%d traffic overlaps)" % overlaps)


func _footprint(collider: CollisionShape3D) -> PackedVector2Array:
	var size := _xz((collider.shape as BoxShape3D).size)
	return Sites.polygon(collider.global_transform, Rect2(-size * 0.5, size))


func _exercise(row: Array, ordinal: int) -> void:
	var seed_value: int = (ordinal << 32) | row[2]
	_context = "%s %s %s seed=%d" % [_district, row[0], Order.keys()[row[1]], seed_value]
	var before := failures
	game._set_road_selection(RacingGame.VEHICLE_IDS.find(row[0]), DrivingHud.Destination.METRO_CITY)
	game._metro_order = row[1]
	game._shift_random.seed = seed_value
	game._prepare_attempt()
	game.start_run()
	var order := game.duty
	var car := game.car
	var pickup := order.target_position
	var spawn := car.global_position
	var balance := game.metro_wallet.balance
	_check(order.district == _district and _local(spawn) and _local(pickup) and spawn.distance_to(pickup) < 32.0
		and _city.nav_target_pos.is_equal_approx(_xz(pickup)) and game.hud._duty_panel.is_visible_in_tree(), "Garage spawn, pickup, HUD and GPS agree")
	_check(absf(spawn.y - Roads.ground_height(_xz(spawn)) - 0.76) < 0.15, "Spawn height follows the road")
	_clearance(car.global_transform, "spawn")
	if _district == "North Heights" and (order is Patrol or order is Ambulance):
		_check_deck_guidance(order)
	if row[1] == Order.CRASH_RESCUE:
		var scene := order.get_node("CrashSite") as RacingGame.MetroCrashSite
		var pose := scene.coupe.global_transform
		if not _incidents.has(_district):
			_incidents[_district] = pose
		_check(_local(pose.origin) and pose.is_equal_approx(_incidents[_district]) and scene.roadside.is_inside_tree(),
			"Police, medic and crane share the same collidable wreck")
	if DisplayServer.get_name() != "headless" and _district in ["Foundry Row", "North Heights"]:
		game._update_camera(1.0)
		await RenderingServer.frame_post_draw
		_check(game.camera.is_current() and game.camera.is_position_in_frustum(pickup), "Desktop chase camera shows the first marker")
		if _district == "North Heights" and row[1] == Order.PRIMARY:
			if order is Ambulance or order is Patrol:
				await _view_arrows(order.incident_pose(), row[0])
			elif order is Refuse:
				await _view_arrows(order._bays[Refuse.TRANSFER].global_transform, "transfer")
	if order is Patrol:
		await _patrol(order)
	elif order is Ambulance:
		await _ambulance(order)
	elif order is Tow or order is CraneRescue:
		await _tow(order)
	elif order is Fire:
		await _fire(order)
	elif order is Refuse:
		await _refuse(order)
	elif order is BoxTruck:
		await _freight(order, row[2])
	elif order is Forklift:
		_forklift(order)
	elif order is Lift:
		_lift(order)
	elif order is Baggage:
		_baggage(order, row[2] == 1)
	if not _check(order.completed and game._shift_jobs_completed == 1 and game.metro_wallet.balance == balance + 8,
			"One completed job paid $8"):
		print(_context, " incomplete at stage ", order.stage, " ", order.detail)
		return
	_orders += 1
	var wait := game._shift_wait
	var finish := car.global_transform
	var old_children := order.find_children("*", "", true, false)
	_operate()
	_step(wait - 0.05)
	_check(wait >= 3.0 and wait <= 6.0 and game.duty == order and game.metro_wallet.balance == balance + 8, "No early dispatch or repeat payment")
	_step(0.06)
	_check(game.duty != order and game.duty.get_script() == order.get_script() and game.duty.district != _district
		and game.car == car and car.global_transform.is_equal_approx(finish) and not _city.nav_target_name.is_empty()
		and game.metro_wallet.balance == balance + 8, "Same kind of work continues in place with a different district")
	await process_frame
	_check(not is_instance_valid(order) and old_children.all(func(node): return not is_instance_valid(node)), "All transient actors, props and colliders were freed")
	if _wreck_bounds.has_volume():
		_check_crash_traffic(false)
		_wreck_bounds = AABB()
	_check(_fixed.size() == 48 and _fixed.keys().all(func(node: Node3D): return node.is_inside_tree() and node.global_transform == _fixed[node]), "The 48 permanent facilities remain in place")
	print(_context, " start=", _xz(spawn), " pickup=", _xz(pickup), " handover=", _xz(finish.origin), " next=%.2fs failures=%d" % [wait, failures - before])


func _check_deck_guidance(order: Fleet) -> void:
	var bay: Node3D = order._call_bay if order is Patrol else order._pickup_bay
	var approach := bay.global_transform.translated_local(Vector3.BACK * 7.5)
	_city.step_navigation(approach.origin, -approach.basis.z, 0.3)
	var arrows := _city.guidance.get_node("RouteChevrons") as MultiMeshInstance3D
	var marker := _city.guidance.get_node("DestinationMarker") as Node3D
	_check(arrows.is_visible_in_tree() and arrows.multimesh.visible_instance_count > 0 and marker.visible
		and is_equal_approx(marker.global_position.y, 12.0), "Pickup route and marker are visible on the summit")
	_check(absf(arrows.global_position.y) < 0.2, "The route batch must not apply the 12 m deck a second time")
	if DisplayServer.get_name() != "headless":
		var point := arrows.to_global(arrows.multimesh.get_instance_transform(0).origin)
		_check(point.y > 12.0 and point.y < 12.2, "Rendered pickup arrow is on the deck at %s" % point)


func _view_arrows(bay: Transform3D, label: String) -> void:
	game.hud.hide()
	game.camera.global_position = bay * Vector3(2.4, 5.0, 9.5)
	game.camera.look_at(bay.origin)
	game.camera.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	_check(game.camera.is_position_in_frustum(bay.origin), label + " arrows framed on desktop")
	if OS.get_cmdline_user_args().has("--pictures"):
		_check(root.get_texture().get_image().save_png("/tmp/wtfc05-%s-arrows.png" % label) == OK, "Saved " + label)
	game.hud.show()


func _rotation(variant_seed: int) -> Dictionary:
	game._set_road_selection(RacingGame.VEHICLE_IDS.find("patrol_car"), DrivingHud.Destination.METRO_CITY)
	game._metro_order = Order.PRIMARY
	game._shift_random.seed = (5 << 32) | variant_seed
	game._prepare_attempt()
	game.start_run()
	var districts: Array[String] = []
	var variants: Array[int] = []
	var remaining := Sites.DISTRICTS.keys()
	remaining.append("")
	var balance := game.metro_wallet.balance
	for number in remaining.size():
		var order := game.duty as Patrol
		_check(order.district in remaining, "A dispatch area cannot repeat before its bag empties")
		remaining.erase(order.district)
		districts.append(order.district)
		variants.append(order.shift_seed % Patrol.VARIANTS.size())
		_place(order._call_bay.global_transform, false)
		_operate()
		_step(6.0)
		_place(order._station_bay.global_transform, false)
		_operate()
		_step(6.0)
		_check(order.completed and game.metro_wallet.balance == balance + 8 * (number + 1), "Each successive order posts a distinct receipt")
		_step(game._shift_wait + 0.01)
		_check(game.duty.district != order.district, "New order cannot immediately repeat the previous district")
	_check(remaining.is_empty(), "Full rotation includes the original inner city")
	print("Patrol rotation ", districts, " variants ", variants)
	return {"districts": districts, "variants": variants}


func _step(seconds: float, throttle := 0.0, brake := 0.0) -> void:
	game.controls.throttle = throttle
	game.controls.brake = brake
	game._physics_process(seconds)


func _operate() -> void:
	game._operate()


func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _local(point: Vector3) -> bool:
	return Roads.district_at(_xz(point)) == _district


func _site(kind: String) -> Dictionary:
	var id := _district.to_snake_case() + "_" + kind
	return Sites.by_id("WestEnd" if id == "west_end_repair" else id)


func _clearance(pose: Transform3D, label: String) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var hull := game.car._road_hull
	query.shape = hull.shape
	query.transform = pose * hull.transform
	query.exclude = [game.car.get_rid()]
	var blockers := []
	for hit in _city.get_world_3d().direct_space_state.intersect_shape(query):
		if hit.collider is StaticBody3D and not hit.collider.is_in_group(&"driving_terrain"):
			blockers.append(hit.collider.get_path())
	_check(blockers.is_empty(), "%s is clear of fixed obstacles %s" % [label, blockers])


func _place(pose: Transform3D, local := true) -> void:
	var car := game.car
	car.global_transform = pose.translated(Vector3.UP * 0.675)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.speed_kph = 0.0
	car.grounded = true
	game.duty.sync_cargo(car)
	if local:
		_check(_local(car.global_position), "Local work stays within the assigned district at %s" % car.global_position)
		_clearance(car.global_transform, "work bay")


func _strike_wall(speed: float) -> void:
	var car := game.car
	var parked := car.global_transform
	var site := _site("repair")
	var wall := _city.get_node("RepairStations/" + site.id + "/BackWall")
	var impacts: Array[float] = []
	var contact := func(body: PhysicsBody3D, velocity: Vector3, other: Vector3, normal: Vector3, _point: Vector3) -> void:
		if body == wall:
			impacts.append((other - velocity).dot(normal))
	var nose := (car._road_hull.shape as BoxShape3D).size.z * 0.5 - car._road_hull.position.z
	car.set_controls(0, 0, 0)
	RenderingServer.render_loop_enabled = false
	await _frames(2)
	_place(site.pose.translated_local(Vector3(0, 0, site.bay.position.y + nose + 0.6)))
	await _frames(15)
	car.road_contact.connect(contact)
	car.linear_velocity = -car.global_basis.z * speed
	await _frames(9)
	car.road_contact.disconnect(contact)
	if _check(not impacts.is_empty() and impacts[0] > speed * 0.9, "Physical contact with the repair wall at %s m/s" % [impacts]):
		_wall_contacts += 1
	var hit_position := car.global_position
	car.set_controls(0, -1, 0)
	await _frames(45)
	RenderingServer.render_loop_enabled = true
	_check(car.reverse_gear and (car.global_position - hit_position).dot(car.global_basis.z) > 0.1,
		"Vehicle physically reverses away from the collision")
	_place(parked.translated(Vector3.DOWN * 0.675), false)
	_step(0.02)


func _detour() -> void:
	var order := game.duty
	var stage := order.stage
	var target := _city.nav_target_pos
	var name := _city.nav_target_name
	var balance := game.metro_wallet.balance
	var tow := order is Tow or order is CraneRescue
	await _strike_wall(27.0 if order is BoxTruck else (25.0 if tow else 16.0))
	game.toggle_pause()
	_check(not game.running, "Pause suspends a loaded order")
	game.toggle_pause()
	if order is BoxTruck:
		game._toggle_metro_repair_navigation()
		_check(order.quality == 1.0 and game.car.damage == 0.0 and not _city.repair_navigation_active
			and _city.nav_target_pos == target and game.duty == order and order.stage == stage and game.metro_wallet.balance == balance,
			"Physical freight collision gives one cargo fault, preserves the manifest and leaves repair unavailable")
		return
	var threshold := RacingGame.CRANE_RECOVERY_DAMAGE if tow else RacingGame.REPAIR_NAVIGATION_DAMAGE
	if not _check(game.car.damage >= threshold and game.car.damage < 1.0,
			"Collision causes repairable damage %.3f" % game.car.damage):
		return
	game._toggle_metro_repair_navigation()
	_check(_city.repair_navigation_active, "A loaded vehicle can request repair guidance")
	game._toggle_metro_repair_navigation()
	_check(not _city.repair_navigation_active and _city.nav_target_pos == target and _city.nav_target_name == name, "Cancellation restores the assigned destination")
	game._toggle_metro_repair_navigation()
	var repair: Dictionary = _city._repair_destination
	if tow:
		game._request_metro_crane()
		_check(game._metro_crane != null and game._metro_crane.station_name == repair.name, "Automatic recovery accepts the loaded truck")
		for tick in 1500:
			if game._metro_crane == null:
				break
			_step(0.25)
		_check(game._metro_crane == null and game.car.global_position.distance_to(repair.bay_pose.origin) < 1.0,
			"Recovery places the loaded vehicle in the routed shop")
	else:
		_place(repair.bay_pose, false)
	_operate()
	_check(game._repair_remaining > 0.0, "The selected repair shop accepts the vehicle")
	_step(RacingGame.REPAIR_SECONDS + 0.1)
	_check(game.car.damage == 0.0 and not _city.repair_navigation_active and game.duty == order and order.stage == stage
		and _city.nav_target_pos == target and _city.nav_target_name == name and game.metro_wallet.balance == balance,
		"Reverse, pause, repair and cancellation preserve the order and its binding")


func _wrong_branch(kind: String, excluded: Array = []) -> void:
	var order := game.duty
	var wrong: Dictionary
	for site in Sites.outer_sites():
		if site.kind == kind and site.district != _district and site.id not in excluded:
			wrong = site
			break
	var previous := [order.stage, order.work_done, game.metro_wallet.balance, _city.nav_target_pos]
	_place(wrong.bay_pose, false)
	_operate()
	_check(not order.locked and not order.completed and previous == [order.stage, order.work_done, game.metro_wallet.balance, _city.nav_target_pos],
		"Wrong %s cannot advance or pay at %s" % [kind, wrong.id])
	_rejections[kind] = _rejections.get(kind, 0) + 1


func _patrol(order: Patrol) -> void:
	_place(order._call_bay.global_transform)
	_operate()
	_check(order.locked and order._officers[0].node.visible, "Patrol deploys both officers")
	_step(6.0)
	var site := _site("police")
	_check(order.stage == Patrol.Phase.TRANSPORT and _city.nav_target_name == site.name and _city.nav_target_pos == _xz(site.bay_pose.origin), "Witness assigned to local forecourt")
	await _detour()
	_wrong_branch("police")
	_check(order.stage == Patrol.Phase.TRANSPORT and not order._witness.node.visible, "Witness remains aboard at wrong substation")
	_place(site.bay_pose)
	_operate()
	_step(6.0)
	_check(order._witness.node.global_position.distance_to(site.pose * site.door) < 0.05, "Escort reaches the police door")


func _ambulance(order: Ambulance) -> void:
	_place(order._pickup_bay.global_transform)
	_operate()
	_check(order.locked and order._world._patient.visible, "Stretcher starts at the pickup")
	_step(6.0)
	var site := _site("er")
	var door: Vector3 = site.pose * site.door
	_check(order.stage == Ambulance.Phase.TRANSFER and not order._route_signs.visible and game.hud._duty_objective.text == site.name
		and game.hud._duty_detail.text.contains(site.name) and not game.hud._duty_detail.text.contains("Market Passage"), "HUD shows the assigned district clinic without the Old Town shortcut")
	AppLocale.set_mode(AppLocale.LanguageMode.ZH_TW)
	game._update_duty_hud()
	var clinic := AppLocale.t(_district) + "急診分院"
	_check(game.hud._duty_objective.text == clinic and game.hud._duty_detail.text.contains(clinic), "Localized directions name the same receiving clinic")
	AppLocale.set_mode(AppLocale.LanguageMode.EN)
	game._update_duty_hud()
	await _detour()
	_step(Ambulance.ROUGH_WARNING_SECONDS + 0.1)
	var navigation := _city.step_navigation(game.car.global_position, -game.car.global_basis.z, 0.3)
	_check(navigation.target_name == site.name and game.hud._duty_objective.text == site.name and _city.nav_target_pos.is_equal_approx(_xz(site.bay_pose.origin))
		and navigation.polyline[-1].distance_to(_city.nav_target_pos) < 0.05 and order._world._handoff.global_position.distance_to(door) < 0.05,
		"Clinic HUD, route endpoint, bay and receiving door agree after repair")
	_wrong_branch("er")
	_place(site.bay_pose.rotated_local(Vector3.UP, PI))
	_operate()
	_check(not order.locked and order.stage == Ambulance.Phase.TRANSFER and not order._world._patient.visible, "Wrong ER and wrong orientation leave the stretcher aboard")
	_place(site.bay_pose)
	_operate()
	_step(6.0)
	_check(order._world._patient.global_position.distance_to(door) < 0.05, "Stretcher reached the clinic entrance")


func _tow(order: Fleet) -> void:
	var crane := order is CraneRescue
	var pickup: Transform3D = order._pickup.global_transform if crane else order._pickup_pose
	var coupe: Node3D = order._coupe if crane else order._items[0]
	_place(pickup.translated_local(Vector3.FORWARD * 10.0))
	_operate()
	_check(not order.locked and order.stage == 0, "Out-of-reach pickup cannot start")
	game.car.reverse_gear = true
	_place(pickup if crane else pickup.translated_local(Vector3.FORWARD * 2.0))
	_operate()
	_step(3.0)
	game.car.reverse_gear = false
	var site := _site("repair")
	_check(order.stage == 1 and _city.nav_target_name == site.name and order._station.id == site.id, "Coupe loaded for designated shop")
	if crane and order.crash_rescue:
		var scene := order.get_node("CrashSite")
		_check(scene.visible and scene.find_children("*", "StaticBody3D", true, false).size() > 0, "Second vehicle still blocks the crash site after lifting")
		if _district == "North Heights":
			var obstacle := scene.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
			var size := (obstacle.shape as BoxShape3D).size
			_wreck_bounds = obstacle.global_transform * AABB(-size * 0.5, size)
			_check_crash_traffic(true)
	await _detour()
	_wrong_branch("repair")
	_place(_site("warehouse").bay_pose)
	_operate()
	var aboard: bool = coupe.get_parent() == game.car if crane else order._load == 1 and coupe.global_position.distance_to(game.car.global_position) < 2.0
	_check(not order.locked and aboard and order.stage == 1, "Wrong shop and freight bay leave the same car aboard")
	_place(order._bay.global_transform if crane else site.bay_pose)
	_operate()
	_step(3.0)
	_check(site.bay.encloses(Tow.coupe_bounds(site, coupe.global_transform)), "The unloaded car clears both shop walls")


func _check_crash_traffic(closed: bool) -> void:
	var actors := _city.actors
	var focus := _wreck_bounds.get_center() + Vector3(55, 0, 4)
	actors.refresh_traffic(focus)
	var approaching := false
	var overlaps := 0
	for tick in 3600:
		actors.step_city(1.0 / 60.0, focus)
		for driver in actors.traffic_cars:
			var offset: Vector3 = _wreck_bounds.get_center() - driver.pos
			if offset.length_squared() > 45.0 * 45.0:
				continue
			if driver.speed > 1.0 and driver.forward.dot(offset) > 0.0:
				approaching = true
			if _wreck_bounds.intersects(driver.body.global_transform * actors._models[driver.kind].bounds):
				overlaps += 1
		if not closed and overlaps > 0:
			break
	if closed:
		_check(approaching and overlaps == 0, "Scheduled traffic approaches without passing through the remaining wreck (%d overlaps)" % overlaps)
	else:
		_check(overlaps > 0, "Traffic crosses the former wreck after cleanup")


func _refuse(order: Refuse) -> void:
	var station := _site("transfer")
	var direction := order._bays[Refuse.TRANSFER].get_node("WorkDirection")
	for arrow: MeshInstance3D in direction.get_children():
		var local: Vector3 = station.pose.inverse() * arrow.global_position
		_check(arrow.is_visible_in_tree() and local.y > 0.11 and local.y < 0.2, "Transfer arrow clears the pavement at %.3f m" % local.y)
	for index in [2, 3, 1, 0, 3]:
		if index == Refuse.TRANSFER:
			var load := order._load
			var collected := order._collected.duplicate()
			_check(load == (1 if order.work_done == 0 else 2), "Early half-load followed by full collection")
			await _detour()
			_wrong_branch("transfer")
			_check(order._collected == collected and order._load == load, "Other transfer cannot empty or change the route")
			_place(station.bay_pose)
		else:
			_place(order._bays[index].global_transform)
		_operate()
		_step(1.7)
		if index == Refuse.TRANSFER:
			_check(order._load == 0 and order.work_done == order._collected.size(), "Only the bound hopper accepts the load")


func _freight(order: BoxTruck, low: int) -> void:
	var warehouse := _site("warehouse")
	var count := {8: 1, 3: 2, 23: 3, 2: 3}
	_place(warehouse.bay_pose)
	_operate()
	_step(2.2)
	_check(order.stage == 1 and order._cargo.size() == count[low], "Warehouse loads the complete manifest")
	var pending := order._pending.duplicate()
	var receivers := order._sites.slice(1).map(func(site: Dictionary): return site.id)
	_check((low == 2) == order._sites.any(func(site: Dictionary): return site.district != _district), "Only the cross-district order leaves this district")
	if low == 23:
		for stop in 3:
			_receiver_approach(Sites.by_id(order._sites[order._active].id))
			order.cycle_stop()
	if order.can_cycle_stop():
		var original := _city.nav_target_pos
		order.cycle_stop()
		_check(original != _city.nav_target_pos, "Cycling freight stops changes GPS")
	await _detour()
	_wrong_branch("warehouse", receivers)
	_check(order._pending == pending and order._cargo_space.get_child_count() == count[low], "Cargo and remaining stops unchanged at wrong dock")
	for index in range(order._bays.size() - 1, 0, -1):
		_place(order._bays[index].global_transform, order._sites[index].district == _district)
		_operate()
		_step(1.4)
		_check(order._pending.size() == index - 1 and order._cargo_space.get_child_count() == index - 1, "Delivery removes exactly one crate and stop")
		_operate()
		_check(not order.locked, "Duplicate delivery cannot move another box")


func _receiver_approach(site: Dictionary) -> void:
	_sweeps += 1
	var start: Vector2 = site.pos - site.dir * 20.0
	var pose := Roads.road_pose(start, site.dir, 1.5)
	var path: PackedVector2Array = _city.step_navigation(pose.origin, -pose.basis.z, 0.3).polyline
	var arrows := _city.guidance.get_node("RouteChevrons") as MultiMeshInstance3D
	_check(arrows.multimesh.visible_instance_count > 0 and arrows.position.y + City.Guidance.CHEVRON_HEIGHT > 0.1075,
		site.id + " freight guidance clears the pavement before entering the driveway")
	if DisplayServer.get_name() != "headless":
		var count := 0
		var lowest := INF
		for i in arrows.multimesh.visible_instance_count:
			var point := arrows.to_global(arrows.multimesh.get_instance_transform(i).origin)
			if Geometry2D.is_point_in_polygon(_xz(point), site.footprint):
				count += 1
				lowest = minf(lowest, point.y - site.pose.origin.y)
		_check(count > 0 and lowest > 0.1075, "%s visible freight arrows above pavement (%d, y=%.3f)" % [site.id, count, lowest])
	_check(path.size() >= 3 and path[-1].distance_to(_city.nav_target_pos) < 0.05
		and path.has(site.entrance), site.id + " GPS enters through the driveway before turning toward the dock")
	_city.invalidate_route()
	var entry := path.find(site.entrance)
	if entry >= 0 and entry + 2 < path.size():
		var inside := path[entry + 1]
		var near := Vector3(inside.x, 0.675, inside.y)
		var local: PackedVector2Array = _city.step_navigation(near, -site.pose.basis.z, 0.3).polyline
		_check(local.size() >= 2 and local[1].distance_to(path[entry + 2]) < 0.05 and local[-1] == path[-1],
			site.id + " follows the same approach when GPS recalculates inside the driveway")
	var query := PhysicsShapeQueryParameters3D.new()
	var hull := game.car._road_hull
	query.shape = hull.shape
	query.exclude = [game.car.get_rid()]
	var hits := {}
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		if a.is_equal_approx(b):
			continue
		var steps := ceili(a.distance_to(b) / 0.4)
		for sample in steps + 1:
			var point := a.lerp(b, float(sample) / steps)
			var truck := Roads.road_pose(point, a.direction_to(b), 1.5).translated(Vector3.UP * 0.675)
			query.transform = truck * hull.transform
			for hit in _city.get_world_3d().direct_space_state.intersect_shape(query):
				if hit.collider is StaticBody3D and not hit.collider.is_in_group(&"driving_terrain"):
					hits[hit.collider.get_path()] = site.pose.inverse() * truck.origin
	_check(hits.is_empty(), "%s GPS swept truck hull clears %s" % [site.id, hits])


func _fire(order: Fire) -> void:
	var a := order._bays[0].global_transform
	var b := order._bays[1].global_transform
	_place(a)
	_operate()
	_step(0.25)
	_operate()
	_check(not order.pump_on and order.work_done == 0 and order._water < Fire.TANK_CAPACITY, "Stowing preserves partial crate rescue")
	var remaining := order._remaining.duplicate()
	await _detour()
	_check(order._remaining == remaining, "Repair preserves partially extinguished fires")
	_place(a.translated_local(Vector3.BACK))
	_operate()
	_step(4.0)
	_check(order.work_done == 1 and not order.pump_on, "Crate fire is out")
	_place(order._refill_bay.global_transform)
	_operate()
	_check(order._refills == 1 and order._water == Fire.TANK_CAPACITY, "Hydrant replenishes the engine")
	_place(b)
	_operate()
	_step(4.0, 0.0, 1.0)
	_check(order._remaining[Fire.Spot.LEFT] == 0.0 and order._remaining[Fire.Spot.RIGHT] > 0.0 and order.work_done == 1, "Brake clears only the left cart")
	_step(4.0, 1.0)
	_step(0.1)
	_check(order.work_done == 2 and not order.locked and not order.completed, "Right cart clears before handover")
	_place(a)
	_operate()
	_check(not order.completed, "Handover requires returning to the last fire")
	_place(b)
	_operate()


func _lift(order: Lift) -> void:
	var site := _site("transit")
	var parking := order._parking.global_transform
	_place(parking.rotated_local(Vector3.UP, PI))
	_operate()
	_check(not order.locked, "Outriggers reject a reversed approach")
	_place(parking)
	var stowed := game.car.work_tip_world()
	_operate()
	_step(0.6)
	_check(order.locked and order._legs == 1.0 and order._unit_kinds == [0, 1], "Legs deploy before removing the old unit")
	var camera := game._chase_framing(-parking.basis.z, parking.basis.x, true, 0.0)
	_check(camera[0].distance_to(parking.origin) < 15.0 and camera[1].distance_to(parking.origin) < 3.0, "Camera frames the deployed crane at its terminal")
	var clear := true
	for index in order._units.size():
		for hooking: bool in [true, false]:
			var target := order.target_position
			_step(0.01)
			var pivot := game.car.crane_pivot_world()
			var arm := _xz(game.car.work_tip_world() - pivot)
			var brake := _xz(target - pivot).angle_to(arm) > 0.0
			for swing in 90:
				_step(0.05, float(not brake), float(brake))
				var tip := game.car.work_tip_world()
				var local: Vector3 = site.pose.inverse() * tip
				clear = clear and local.x > site.bay.end.x + Lift.UNIT_SIZE.x * 0.5
				if _xz(tip - target).length() < 0.05:
					break
			_check(_xz(game.car.work_tip_world() - target).length() < 0.05, "Pedal slew reaches the requested unit or pad")
			_operate()
			_check(order._carrying == hooking and order.work_done == index + int(not hooking), "Work hooks or seats one unit in sequence")
		var pad := order._recycling if index == 0 else order._base
		_check(_xz(order._units[index].global_position - pad.global_position).length() < 0.05, "Units land on recycle pad and base")
	_check(clear and order.locked and not order.completed, "Boom clears passenger bay and waits for stow")
	_operate()
	_step(0.6)
	_check(not order.locked and game.car.work_tip_world().distance_to(stowed) < 0.05, "Crane stows before handover")


func _forklift(order: Forklift) -> void:
	for count in 2:
		var index := order._pallet_index
		var level := order._rack_levels[index]
		var pallet := order._pallets[index]
		_place(order._fork_stop.global_transform)
		_operate()
		_check(order._phase == Forklift.Phase.CARRY, "Pallet lifts from its marked floor bay")
		for mistake: bool in [true, false]:
			if count == 1 and mistake:
				continue
			_place(order._fork_stop.global_transform)
			_operate()
			_step(0.12 if mistake and level == 1 else 3.0, 1.0)
			_step(0.02)
			if mistake and level == 0:
				_step(3.0, 1.0)
				_step(0.02)
			_operate()
			var shelf := order._rack_socket(index, 1 - level if mistake else level)
			_check(pallet.global_transform.is_equal_approx(shelf) and order.work_done == count, "Pallet seats without premature credit")
			if mistake:
				_check(order.quality == 1.0 and order.action_label == "RE-FORK", "Wrong level requires recovery")
				_operate()
			game.car.reverse_gear = true
			game.car.global_position += game.car.global_basis.z * 0.4
			_step(0.05)
			_check(order.work_done == count and order._phase == Forklift.Phase.WITHDRAW, "Partial withdrawal leaves forks inserted")
			game.car.global_position += game.car.global_basis.z * 1.6
			_step(0.05)
			game.car.reverse_gear = false
			_check(order.work_done == count + int(not mistake) and (not mistake or order._phase == Forklift.Phase.CARRY), "Full withdrawal recovers a mistake or credits the assigned shelf")
	_place(order._handover.global_transform)
	_operate()


func _baggage(order: Baggage, angled: bool) -> void:
	_place(order._bays[1].global_transform)
	_operate()
	_check(not order.locked and order.work_done == 0, "Blue cannot be hooked before gold")
	for index in 2:
		_place(order._bays[index].global_transform)
		_operate()
		_step(1.0)
		_check(order.work_done == index + 1, "One more cart attached")
	var site := _site("transit")
	var road: float = site.apron.end.y + 4.5
	var corner := Vector3(8, 0, road - 8)
	var path: Array[Transform3D] = []
	for i in 24:
		path.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(20.0 - i * 0.5, 0, road)))
	for i in 25:
		var turn := i * PI / 48
		path.append(Transform3D(Basis(Vector3.UP, PI * 0.5 - turn), corner + Vector3(-sin(turn), 0, cos(turn)) * 8.0))
	for i in 26:
		path.append(Transform3D(Basis.IDENTITY, Vector3(0, 0, road - 8.5 - i * 0.5)))
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.55, 1.2, 2.25)
	query.shape = box
	query.exclude = [game.car.get_rid()]
	var approach: Transform3D = site.pose * path[0]
	for i in range(20, 0, -1):
		_place(approach.translated_local(Vector3.BACK * i * 0.5), false)
		_step(0.08)
	var clear := true
	for pose in path:
		_place(site.pose * pose, false)
		_step(0.08)
		for i in 2:
			var wagon := order._items[i]
			query.transform = wagon.global_transform.translated(Vector3.UP * 0.85)
			var hits := _city.get_world_3d().direct_space_state.intersect_shape(query)
			var hitch := order._hitch(game.car, i)
			clear = clear and _local(wagon.global_position) and not hits.any(func(hit: Dictionary): return hit.collider is StaticBody3D) \
				and absf(_xz(wagon.global_position - hitch.origin).length() - Baggage.DRAWBAR) < 0.03
	_check(clear, "Two attached carts clear the street corner and terminal driveway")
	var parking: Transform3D = site.bay_pose
	if _district == "West End" and not angled:
		var extreme := parking.translated_local(Vector3(6, 0, -9)).rotated_local(Vector3.UP, PI * 0.5)
		for i in range(20, -1, -1):
			_place(extreme.translated_local(Vector3.BACK * i * 0.5), false)
			_step(0.08)
		_operate()
		_check(not order.locked and not order.completed and order.work_done == 2, "Wall-side turn must leave both carts coupled")
	if angled:
		parking = parking.translated_local(Vector3(-1, 0, 2)).rotated_local(Vector3.UP, deg_to_rad(25))
	if not order.locked:
		_place(parking)
		_operate()
	var hull := game.car._road_hull
	var half := (hull.shape as BoxShape3D).size * 0.5
	var tug := Sites.polygon(hull.global_transform, Rect2(-_xz(half), _xz(half) * 2.0))
	var intersections := [0, 0]
	var crossed := false
	var blocked := false
	for frame in 70:
		if order.completed:
			break
		_step(1.0 / 60.0)
		var previous := PackedVector2Array()
		for i in 2:
			query.transform = order._items[i].global_transform.translated(Vector3.UP * 0.85)
			for hit in _city.get_world_3d().direct_space_state.intersect_shape(query):
				if hit.collider is StaticBody3D:
					blocked = true
			var deck := Sites.polygon(order._items[i].global_transform, Rect2(-0.775, -1.125, 1.55, 2.25))
			if not Geometry2D.intersect_polygons(deck, tug).is_empty():
				intersections[i] += 1
			if i == 1 and not Geometry2D.intersect_polygons(deck, previous).is_empty():
				crossed = true
			previous = deck
	_check(intersections == [0, 0], "Gold and blue cart decks stay outside the tug hull during release %s" % [intersections])
	_check(not crossed, "The two carts stay separate during release")
	_check(not blocked, "Both carts clear the terminal throughout release")
	for cart in order._items:
		_check(cart.global_position.distance_to(site.pose * site.anchors.claim) < 3.3, "Cart left at baggage claim")


func _nearest_services() -> void:
	_context = _district + " emergency"
	for kind: String in ["er", "police", "repair"]:
		var site := _site(kind)
		var point: Vector2 = Roads.sample_edge(Roads.edge_by_id(site.edge_id), site.dist_m - site.side * 16.0).pos
		var nearest := _city.closest_facility(kind, point, site.dir)
		_check(nearest.site.id == site.id and absf(nearest.distance - 16.0) < 0.05, "Nearest receiving " + kind + " is directly ahead")
		var alternate := _city.closest_facility(kind, point, site.dir, false, func(s: Dictionary): return s.id != site.id)
		_check(alternate.site.id != site.id and alternate.distance > nearest.distance, "Unavailable " + kind + " excluded")
		_place(Roads.road_pose(point, site.dir, 1.5), false)
		var car := game.car
		if kind == "repair":
			_city.request_repair_navigation(car.global_position, -car.global_basis.z)
			var rescue := _city.crane_recovery_route(car.global_position, -car.global_basis.z)
			_check(_city.nav_target_name == site.name and rescue.site.id == site.id and rescue.site.pose == site.pose, "Repair GPS and automatic crane agree")
			_city.dismiss_repair_navigation(false)
		elif kind == "police":
			var crane := Recovery.Bodywork.new(Recovery.Bodywork.Kind.MOBILE_CRANE, Recovery.CRANE_RADIUS, Color("f3a434"))
			_city.add_child(crane.model)
			var escort := Escort.new()
			_city.add_child(escort)
			escort.setup_escort(car, _city, crane)
			escort.skip()
			escort.frame_camera(game.camera, true)
			_check(escort.caption == site.name and escort._driver.node.global_position.distance_to(site.pose * site.door) < 0.05
				and game.camera.global_position.distance_to(site.pose * site.anchors.camera) < 0.05
				and escort._patrol.model.global_basis.z.dot(site.pose.basis.z) < -0.99, "Violation escort uses the closest forecourt, heading, door and camera")
			car.show()
			escort.free()
