extends "res://tests/metro_traffic_benchmark.gd"

const Delivery = RacingGame.ScooterPickup
const Phase = Delivery.Phase
const ScooterSmoke = preload("res://tests/metro_scooter_smoke.gd")
const TEST_SEED := 51923
const DELI := &"CityBuilding_052"
const BISTRO := &"CityBuilding_157"

var city: City
var desktop := DisplayServer.get_name() != "headless"


func _run() -> void:
	var storage := DirAccess.create_temp("metro-expansion")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("expansion.cfg")
	root.add_child(game)
	await _frames(4)
	AppLocale.set_mode(AppLocale.LanguageMode.EN)
	game._shift_random.seed = TEST_SEED
	seed(TEST_SEED)
	_tap(game.hud._vehicle, 0.08)
	game._driving_preferences.values[&"metro_rules"] = 1
	game._driving_preferences.values[&"metro_traffic"] = 2
	_tap(game.hud._metro_duty_button)
	await _frames(25)
	city = game.track as City
	if _check(game.running and game.duty is Delivery and game.metro_rules_active, "Metro Duty starts scooter delivery"):
		await _lantern(false)
		await _lantern(true)
		for closed: StringName in [Delivery.FESTIVAL_MAIN, Delivery.FESTIVAL_SIDE, &"both"]:
			await _lantern_collapse(closed)
			await _waiting_lantern(closed, false)
			await _waiting_lantern(closed, true)
		for rules: bool in [true, false]:
			for scenario: String in ["smooth", "light", "before", "boxed"]:
				await _soup(rules, scenario)
		for tier in 3:
			await _rotation(tier)
		await _leave_delivery()
		await verify_expansion_traffic()
	game.queue_free()
	await _frames(3)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro expansion %s seed %d: %d checks, %d failures" % [DisplayServer.get_name(), TEST_SEED, checks, failures])
	quit(int(failures > 0))


func _restart(tier: int, rules: bool) -> void:
	game._driving_preferences.values[&"metro_traffic"] = tier
	game._driving_preferences.values[&"metro_rules"] = int(rules)
	game.restart_run()
	await _frames(25)
	if game.camera_mode != 0:
		_key(KEY_C)
		await _frames(2)
	_check(game.metro_rules_active == rules and city.actors.equivalent_count == TOTALS[tier]
			and game.duty.order.event == &"" and game.duty.order.phase == Phase.TO_SHOP,
			"A regular order opens the selected shift")


func _handoff(duty: Delivery, pickup: bool) -> void:
	var car := game.car
	var bike := car.scooter
	var site := duty.dispatch.sites[duty.order.pickup_site_id if pickup else duty.order.dropoff_site_id]
	var bag := duty.meal
	await _park(duty.bay)
	var pose := car.global_transform
	var edge := Roads.edge_by_id(site.edge_id)
	car.global_position -= pose.basis.x * (edge.width - 2.5)
	_key(KEY_F)
	_check(not car.freeze and duty.order.phase == (Phase.TO_SHOP if pickup else Phase.TO_CUSTOMER),
			"Opposite curb refuses " + String(site.id))
	car.global_transform = pose
	_key(KEY_F)
	_key(KEY_F)
	if not _check(duty.park_lock and car.freeze and bike.handoff_active and duty.order.phase == (Phase.COLLECTING if pickup else Phase.HANDING_OVER),
			"Only one handoff starts at " + String(site.id)):
		return
	game._physics_process(1.5)
	await _frames(3)
	city.actors.step_city(0.21, bike.rider.global_position)
	_check(not car.is_ancestor_of(bike.rider) and car.visible and city.actors.traffic_center.is_equal_approx(car.global_position)
			and bike.rider.global_position.distance_to(car.global_position) > 0.5, "The parked scooter remains the traffic center while its rider walks")
	game._physics_process(20.0)
	await _frames(3)
	_check(not car.freeze and not bike.handoff_active and bike.rider.get_parent() == bike.body and game.camera_mode == 0 and not car.visible
			and duty.meal == bag and bag.get_parent() == (bike.box if pickup else duty.customer_hand)
			and game.find_children("MealBag", "Node3D", true, false).size() == 1
			and duty.order.phase == (Phase.TO_CUSTOMER if pickup else Phase.COMPLETE), "One bag transfers and first person returns at " + String(site.id))


func _event_order(district: String, rules: bool) -> Delivery:
	await _restart(2, rules)
	var first := game.duty as Delivery
	await _handoff(first, true)
	await _handoff(first, false)
	_check(game._clean_streak == 1 and game._shift_jobs_completed == 1, "A clean regular delivery precedes " + district)
	var show := city.events._festival if district == "Civic Circle" else city.events._regatta
	var fleet := city.actors.traffic_root.get_children()
	city.events.advance(show.position, 1.0)
	var dispatch := first.dispatch
	dispatch.remaining.assign([district, "Midtown Strip"])
	var shop := DELI if district == "Civic Circle" else BISTRO
	dispatch.shops.assign([dispatch.sites[shop]])
	game._physics_process(6.0)
	var duty := game.duty as Delivery
	_check(show.visible and duty != first and duty.district == district and duty.order.pickup_site_id == shop,
			"An active show issues a validated order from the selected shop")
	var person := duty.customer
	city.events.advance(show.position, show.duration)
	_check(city.events.delivery_event(district) == &"" and not show.visible and duty.customer == person and person.is_visible_in_tree() and city.actors.equivalent_count == 154
			and city.actors.traffic_root.get_children() == fleet, "Ending the show preserves the unserved customer and selected fleet")
	await _frames(3)
	return duty


func _after_event(duty: Delivery, expected_balance: int, streak: int) -> void:
	var old_order := duty.order.id
	var old_bag := duty.meal.get_instance_id()
	var recipient := duty.customer.get_instance_id()
	for repeat in 5:
		_key(KEY_F)
	var wallet := game.metro_wallet
	_check(game._shift_jobs_completed == 2 and game._clean_streak == streak and wallet.balance == expected_balance
			and duty.completed and game._shift_wait > 0.0 and city.nav_target_name.is_empty(), "Exactly one event completion, payment and Clean result")
	game._physics_process(6.0)
	await _frames(3)
	_check(game.duty.order.id != old_order and game.duty.order.event == &"" and not is_instance_id_valid(old_bag) and not is_instance_id_valid(recipient)
			and game.find_children("MealBag", "Node3D", true, false).size() == 1 and game.hud._map.poi_markers.size() == 1
			and game._shift_jobs_completed == 2 and wallet.balance == expected_balance, "A single ordinary shop replaces all earlier guidance and recipients")
	for prop: String in ["CustomerLantern", "RegattaVendor", "SoupBowl", "SoupStain", "Entrance"]:
		_check(game.find_children(prop, "Node3D", true, false).is_empty(), "No old " + prop + " on the next normal order")


func _picture(label: String, subject: Node3D, offset: Vector3, height := 0.0) -> void:
	if not desktop:
		return
	var camera := Camera3D.new()
	game.add_child(camera)
	var target := subject.global_position + Vector3.UP * height
	camera.global_position = target + subject.global_basis * offset
	camera.look_at(target)
	camera.make_current()
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("/tmp/wtfc09-" + label + ".png") == OK, "Rendered " + label)
	camera.free()
	game.camera.make_current()


func _road_open(site: Dictionary) -> void:
	var road := Roads.sample_edge(Roads.edge_by_id(site.edge_id), site.dist_m)
	var query := PhysicsShapeQueryParameters3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(2.6, 2.5, 5.0)
	query.shape = hull
	query.exclude = [game.car.get_rid()]
	for body in city.actors.traffic_root.get_children():
		query.exclude = query.exclude + [body.get_rid()]
	var middle := Vector3(road.pos.x, site.bay.y + 1.6, road.pos.y)
	query.transform = Transform3D(Basis.looking_at(site.forward), middle - site.forward * 7.0)
	query.motion = site.forward * 14.0
	var space := game.get_world_3d().direct_space_state
	_check(space.intersect_shape(query).is_empty() and space.cast_motion(query)[0] == 1.0, "A full vehicle can pass the event curb at " + String(site.id))


func _shop_queue(duty: Delivery) -> void:
	var actors := city.actors
	await _park(duty.bay)
	_key(KEY_F)
	game._physics_process(1.5)
	var parked := game.car.global_position
	var local := duty.bay.global_transform.affine_inverse()
	var queued := {}
	var clear := true
	for tick in 900:
		actors.step_city(1.0 / 30.0, game.car.scooter.rider.global_position)
		for driver in actors.traffic_cars:
			var pos: Vector3 = local * driver.pos
			if pos.length() > 24.0:
				continue
			var hull: Vector3 = driver.body.damage.hull
			var bounds: AABB = (local * driver.body.transform) * AABB(-hull * 0.5, hull)
			clear = clear and not Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z).intersects(Rect2(-1.2, -2.4, 2.4, 4.8))
			if pos.z > 2.4 and pos.z < 18.0 and driver.speed < 0.1 and driver.braking:
				queued[driver.slot] = true
	_check(clear and not queued.is_empty() and actors.traffic_center.is_equal_approx(parked), "High traffic queues outside the occupied deli bay")
	game._physics_process(20.0)
	game.car.global_position = parked + duty.dispatch.sites[DELI].forward * 32.0
	var passed := false
	for tick in 450:
		actors.step_city(1.0 / 30.0, game.car.global_position)
		for driver in actors.traffic_cars:
			var pos: Vector3 = local * driver.pos
			if queued.has(driver.slot) and pos.z < -3.0 and pos.length() < 18.0 and driver.speed > 1.0:
				passed = true
	_check(passed, "The queued driver continues after the scooter leaves")
	print("High deli queue ", queued.keys(), " clear ", clear, " passed ", passed)
	await _park_at_site(duty.dispatch.sites[DELI])


func _park_at_site(site: Dictionary) -> void:
	game.car.reset_to(Transform3D(Basis.looking_at(site.forward), site.bay + Vector3.UP * 0.76))
	await _frames(25)


func _passes(site: Dictionary) -> int:
	var actors := city.actors
	actors.reset_actors()
	var focus: Vector3 = site.entrance
	actors.refresh_traffic(focus)
	var previous := {}
	var count := 0
	for tick in 1800:
		actors.step_city(1.0 / 30.0, focus)
		var now := {}
		for driver in actors.traffic_cars:
			var offset: Vector3 = driver.pos - site.bay
			var along: float = offset.dot(site.forward)
			if absf(offset.dot(site.curb.basis.x)) > 16 or absf(along) > 10:
				continue
			if previous.has(driver.slot) and previous[driver.slot] * along < 0 and driver.speed > 0.0:
				count += 1
			now[driver.slot] = along
		previous = now
	return count


func _lantern(side_first: bool) -> void:
	var duty := await _event_order("Civic Circle", true)
	if not _check(duty.order.event == &"lantern_festival" and duty.customer.has_node("CustomerLantern"), "Lantern recipient is ready before pickup"):
		return
	var start := game.metro_wallet.balance
	await _shop_queue(duty)
	var main := duty.bay
	var side := duty.other_bay
	var order := duty.order
	var main_site := duty.dispatch.sites[order.dropoff_site_id]
	var side_site := duty.dispatch.sites[order.alternate_site_id]
	if not _check(side != null and main.is_visible_in_tree() and side.is_visible_in_tree() and main.has_node("Entrance/Beacon")
			and side.has_node("Entrance/Beacon") and game.hud._map.poi_markers.size() == 2, "Two live curbs and both map markers before choosing"):
		return
	var lantern := duty.customer.get_node("CustomerLantern") as Node3D
	_check(lantern.is_visible_in_tree() and lantern.global_position.y > duty.customer.global_position.y + 1.8
			and lantern.get_child(0).material_override.emission_enabled, "Customer raises the glowing lantern")
	_road_open(main_site)
	_road_open(side_site)
	var main_m: float = city.active_route.distance_m
	AppLocale.set_mode(AppLocale.LanguageMode.ZH_TW)
	await _frames(2)
	_check(main.get_node("Entrance/Caption").text == "正門 · 近路車多" and side.get_node("Entrance/Caption").text == "側門 · 繞路車少"
			and game.hud._duty_progress.text == "燈會散場", "Both live gates and duty reflect a language change")
	AppLocale.set_mode(AppLocale.LanguageMode.EN)
	_key(KEY_L)
	await _frames(2)
	var side_m: float = city.active_route.distance_m
	var main_count := _passes(main_site)
	var side_count := _passes(side_site)
	print("Lantern High seed ", Actors.TRAFFIC_SEED, " from ", DELI, " metres ", [main_m, side_m], " passes/60s ", [main_count, side_count], " side first ", side_first)
	_check(main_m < side_m and main_count > side_count and game.hud._duty_objective.text.contains("quiet")
			and game.hud._duty_detail.text.contains("busy"), "Long quiet and short busy GPS choices are visible before selection")
	if not side_first:
		_key(KEY_L)
		await _frames(2)
	var selected := side if side_first else main
	var rejected := main if side_first else side
	var selected_site := side_site if side_first else main_site
	await _picture("lantern-" + ("side" if side_first else "main"), duty.customer, Vector3(1.25, 0.72, 3.3), 1.32)
	await _picture("gate-" + ("side" if side_first else "main"), selected, Vector3(-3.5, 5.4, 9.5), 1.25)
	await _park(rejected)
	game.car.linear_velocity = -rejected.global_basis.z * 4
	_key(KEY_F)
	_check(not duty.locked and main.visible and side.visible and order.phase == Phase.TO_CUSTOMER
			and duty.customer.global_position.distance_to(rejected.global_position) < 12.0, "The recipient meets the rider but a rolling pass cannot choose an entrance")
	await _park_at_site(duty.dispatch.sites[DELI])
	city.actors.reset_actors()
	city.actors.refresh_traffic(game.car.global_position)
	city.invalidate_route()
	game._update_metro_navigation(city, 0.0)
	_check(await _ride_scooter_gps(selected), "Ride the selected GPS leg without colliding")
	_key(KEY_L)
	_key(KEY_F)
	_check(duty.locked and order.phase == Phase.HANDING_OVER and order.dropoff_site_id == selected_site.id and not is_instance_valid(rejected)
			and not duty.can_cycle_stop() and city.nav_target_pos == selected_site.pos and game.hud._map.poi_markers.size() == 1,
			"Work locks the actual curb immediately, even with the other GPS preview")
	_key(KEY_F)
	game._physics_process(20.0)
	await _park_at_site(main_site if side_first else side_site)
	_key(KEY_F)
	await _after_event(duty, start + 8, 2)


func _close_entrances(closed: StringName) -> void:
	for id: StringName in [Delivery.FESTIVAL_MAIN, Delivery.FESTIVAL_SIDE]:
		if closed == &"both" or id == closed:
			var building := city.get_node("CityBuildings/" + String(id))
			building.apply_crash_impact(150000.0, Vector3.FORWARD, building.global_position + Vector3.BACK)
			_check(not City.CityScenery.delivery_site_open(city, id), "Festival entrance closes at " + String(id))


func _waiting_lantern(closed: StringName, collecting: bool) -> void:
	var duty := await _event_order("Civic Circle", true)
	var order := duty.order
	var shop := duty.dispatch.sites[order.pickup_site_id]
	var recipient := duty.customer
	var lantern := recipient.get_node("CustomerLantern") as Node3D
	var balance := game.metro_wallet.balance
	if collecting:
		await _park(duty.bay)
		_key(KEY_F)
		game._physics_process(1.5)
	var detail := duty.detail
	var clerk_pose := duty.clerk.global_transform
	var bay_pose := duty.bay.global_transform
	var nav := city.nav_target_name
	_check(order.dropoff_site_id == Delivery.FESTIVAL_MAIN and order.alternate_site_id == Delivery.FESTIVAL_SIDE
			and recipient.global_position.distance_to(duty.dispatch.sites[Delivery.FESTIVAL_MAIN].entrance) < 1.0,
			"The lantern customer waits at the main entrance during pickup")
	_close_entrances(closed)
	await _frames(2)
	var site := duty.dispatch.sites[order.dropoff_site_id]
	var distance := recipient.global_position.distance_to(site.entrance)
	print("Waiting lantern ", Phase.keys()[order.phase], " closed ", closed, " -> ", site.id, " distance ", distance)
	_check(duty.order == order and order.phase == (Phase.COLLECTING if collecting else Phase.TO_SHOP)
			and duty.park_lock == collecting and game.car.freeze == collecting and duty.detail == detail
			and duty.bay.global_transform == bay_pose and duty.clerk.global_transform == clerk_pose and duty.clerk.is_visible_in_tree()
			and duty.counter == shop.entrance and duty.meal.get_parent() == duty.clerk_hand
			and city.nav_target_name == nav and city.nav_target_pos == shop.pos and game.hud._map.poi_markers.size() == 1,
			"Closing a recipient entrance preserves the pickup, its guidance and handoff state")
	_check(order.alternate_site_id == &"" and site.district == "Civic Circle" and City.CityScenery.delivery_site_open(city, site.id)
			and (closed == &"both" or site.id == (Delivery.FESTIVAL_SIDE if closed == Delivery.FESTIVAL_MAIN else Delivery.FESTIVAL_MAIN))
			and not Roads.delivery_route(shop.bay, site, shop.forward, true).is_empty(),
			"A surviving entrance takes priority over a routable replacement in the same district")
	_check(duty.customer == recipient and distance < 1.0 and lantern.is_visible_in_tree()
			and lantern.global_position.distance_to(site.entrance + Vector3.UP * 2.0) < 2.0,
			"Customer and lantern move before pickup ends")
	if collecting:
		game._physics_process(20.0)
		await _frames(3)
	else:
		await _handoff(duty, true)
	_check(order.phase == Phase.TO_CUSTOMER and city.nav_target_pos == site.pos and duty.other_bay == null
			and duty.meal.get_parent() == game.car.scooter.box and game.metro_wallet.balance == balance,
			"Boxing activates the relocated curb without early income")
	await _handoff(duty, false)
	await _after_event(duty, balance + 8, 2)


func _lantern_collapse(closed: StringName) -> void:
	var duty := await _event_order("Civic Circle", true)
	var balance := game.metro_wallet.balance
	var order := duty.order
	var recipient := duty.customer
	var lantern := recipient.get_node("CustomerLantern") as Node3D
	await _handoff(duty, true)
	if closed == Delivery.FESTIVAL_MAIN:
		_key(KEY_L)
	var survivor := duty.dispatch.sites[Delivery.FESTIVAL_SIDE if closed == Delivery.FESTIVAL_MAIN else Delivery.FESTIVAL_MAIN]
	var lost := duty.other_bay
	var lost_marker := lost.get_node("Entrance")
	await _park(lost)
	var origin := recipient.global_position
	_check(origin.distance_to(lost.global_position) < 12.0 and origin.distance_to(survivor.entrance) > 100.0,
			"Customer waits by the unselected lantern entrance before collapse")
	_close_entrances(closed)
	await _frames(2)
	var site := duty.dispatch.sites[order.dropoff_site_id]
	var distance := recipient.global_position.distance_to(site.entrance)
	print("Lantern collapse ", closed, " -> ", site.id, " customer distance ", distance)
	_check(duty.order == order and order.phase == Phase.TO_CUSTOMER and duty.meal.get_parent() == game.car.scooter.box
			and not is_instance_valid(lost_marker) and not duty.can_cycle_stop() and game.hud._map.poi_markers.size() == 1
			and city.nav_target_pos == site.pos and site.district == "Civic Circle" and City.CityScenery.delivery_site_open(city, site.id)
			and (site.id == survivor.id if closed != &"both" else site.id not in [Delivery.FESTIVAL_MAIN, Delivery.FESTIVAL_SIDE]),
			"Only a reachable, intact Civic Circle curb remains for the boxed meal")
	_check(duty.customer == recipient and lantern.is_visible_in_tree() and distance < 2.0
			and lantern.global_position.distance_to(site.entrance + Vector3.UP * 2.0) < 2.0
			and duty.customer_hand.global_position.distance_to(duty.counter) < 2.0, "Recipient and lantern move with the surviving handoff")
	_key(KEY_F)
	_check(order.phase == Phase.TO_CUSTOMER and not duty.locked, "A destroyed entrance cannot accept delivery")
	await _handoff(duty, false)
	_check(duty.meal.global_position.distance_to(site.entrance) < 2.0, "The recipient takes the bag at the actual door")
	await _after_event(duty, balance + 8, 2)


func _crash(speed: float) -> void:
	var car := game.car
	var body := city.actors.parked_bodies[0]
	var gap := (car._road_hull.shape as BoxShape3D).size.z * 0.5 - car._road_hull.position.z + body.damage.hull.z * 0.5 + 0.28
	car.reset_to(body.global_transform.translated_local(Vector3(0, 0.76, gap)))
	await _frames(20)
	var heavy := speed > 4.0
	var landing: Array[int] = []
	var contacts: Array[Dictionary] = []
	var record := func(_impact: float, direction: Vector3) -> void:
		if direction.y > 0.7:
			landing.append(Engine.get_physics_frames())
	var contact := func(target: PhysicsBody3D, strength: float, _normal: Vector3) -> void:
		if target == body:
			contacts.append({"frame": Engine.get_physics_frames(), "speed": strength / car.mass})
	car.collision_event.connect(record)
	car.free_drive_impact.connect(contact)
	if heavy:
		car.global_position.y += 0.18
		for frame in 30:
			await process_frame
			if not landing.is_empty():
				break
	car.linear_velocity = -car.global_basis.z * speed
	await _frames(45)
	car.collision_event.disconnect(record)
	car.free_drive_impact.disconnect(contact)
	if heavy:
		print("Consecutive impacts ", landing, " -> ", contacts)
		_check(not landing.is_empty() and not contacts.is_empty() and contacts[0].frame - landing[0] == 4
				and absf(contacts[0].speed - 7.94) < 0.1, "A 0.18 m landing precedes the heavy contact by four physics frames")
	_check(not contacts.is_empty() and (contacts[0].speed > 4.0) == heavy and game._road_crash.active == (heavy and game.metro_rules_active),
			"Physical contact at %.1f m/s produces the expected impact and accident" % speed)
	if game._road_crash.active:
		for frame in 600:
			if not game._road_taken_over():
				break
			await process_frame
		_check(not game._road_taken_over() and not car.freeze and game.metro_wallet.history.back().kind == "crash"
				and game.metro_wallet.history.back().amount == -3, "Responders finish and bill the accident separately")


func _soup(rules: bool, scenario: String) -> void:
	var duty := await _event_order("Harborfront", rules)
	var wallet := game.metro_wallet
	var balance := wallet.balance
	var income := wallet.last_income_id
	var history := wallet.history.duplicate(true)
	var spill := scenario == "boxed"
	var fine := 3 if rules and scenario in ["boxed", "before"] else 0
	if not _check(duty.order.event == &"harbor_soup" and duty.customer.has_node("RegattaVendor")
			and duty.meal.has_node("SoupBowl") and not duty.soup_stain.visible, "Soup and regatta vendor are bound to the order"):
		return
	if scenario == "before":
		await _crash(8.0)
	_check(not duty.soup_stain.visible and game._clean_streak == 1 and duty.meal.get_parent() == duty.clerk_hand, "The clerk still holds an unstained bag")
	var stains: Array[bool] = []
	var contact := func(_previous: Node3D, _holder: Node3D) -> void: stains.append(duty.soup_stain.visible)
	game.car.scooter.meal_contact.connect(contact)
	await _handoff(duty, true)
	_check(not duty.soup_stain.visible and duty.meal.get_parent() == game.car.scooter.box, "Handoff leaves a clean, sealed bowl")
	if scenario == "light" or spill:
		await _crash(8.0 if spill else 2.7)
	_check(duty.soup_stain.visible == spill and game._clean_streak == int(not spill) and wallet.balance == balance - fine,
			"Only a boxed heavy crash stains the bag and breaks Clean")
	_road_open(duty.dispatch.sites[duty.order.dropoff_site_id])
	if scenario in ["before", "smooth"] and rules:
		_check(await _ride_scooter_gps(duty.bay), "A smooth ride from the bistro reaches the regatta with no new collision")
	else:
		await _park(duty.bay)
	_tap(game.hud._work_button)
	game._physics_process(3.0)
	await _frames(3)
	_check(duty.meal.get_parent() == game.car.scooter.meal_hand and duty.meal.get_node("SoupBowl").is_visible_in_tree()
			and duty.soup_stain.is_visible_in_tree() == spill, "Rider carries the single bowl and its actual stain state")
	if rules and scenario in ["boxed", "before"]:
		await _picture(scenario, duty.meal, Vector3(-0.58, 0.30, 0.70), -0.17)
	game._physics_process(20.0)
	game.car.scooter.meal_contact.disconnect(contact)
	_check(stains == [false, false, spill, spill], "Stain status at clerk, box, rider and vendor handoffs")
	if rules and scenario in ["boxed", "before"]:
		await _picture("vendor-" + scenario, duty.customer, Vector3(-0.8, 0.55, 2.0), 1.0)
		await _picture("bag-" + scenario, duty.meal, Vector3(-0.31, 0.22, 0.67), -0.17)
	_check(duty.meal.get_parent() == duty.customer_hand and duty.soup_stain.is_visible_in_tree() == spill, "The same bag reaches the vendor")
	var receipt := balance - fine + (8 if rules else 0)
	await _after_event(duty, receipt, 0 if spill else 2)
	_check((wallet.last_income_id == income + 1 and wallet.history.back().amount == 8 and wallet.history.back().kind == "duty") if rules
			else (wallet.last_income_id == income and history == wallet.history), "Order income and accident fees remain independent")
	print("Soup ", scenario, " rules ", rules, " balance ", balance, " -> ", wallet.balance, " Clean ", game._clean_streak)


func _rotation(tier: int) -> void:
	if tier == DrivingPreferences.TrafficDensity.HIGH:
		seed(TEST_SEED)
	await _restart(tier, true)
	var served := {}
	var balance := game.metro_wallet.balance
	for index in 16:
		var duty := game.duty as Delivery
		var shop := duty.dispatch.sites[duty.order.pickup_site_id]
		var building := city.get_node("CityBuildings/" + String(shop.id))
		var predicate := func(label: Label3D) -> bool: return label.is_visible_in_tree() and label.text == shop.name
		_check(shop.food and building.find_children("*", "Label3D", false, false).any(predicate) and not served.has(duty.district),
				"Physical food shop and unique district " + duty.district)
		served[duty.district] = true
		if tier == DrivingPreferences.TrafficDensity.HIGH and duty.order.event == &"lantern_festival":
			var side := duty.dispatch.sites[Delivery.FESTIVAL_SIDE]
			_close_entrances(Delivery.FESTIVAL_MAIN)
			await _frames(2)
			_check(duty.order.dropoff_site_id == side.id and duty.customer.global_position.distance_to(side.entrance) < 1.0,
					"Natural lantern order moves immediately to the side entrance")
			await _frames(238)
			_check(city.nav_target_pos == shop.pos and duty.customer.global_position.distance_to(side.entrance) < 1.0,
					"Waiting 240 frames keeps the customer at the side entrance and GPS on the shop")
			print("Natural lantern order ", index + 1, " after 240 frames ", duty.order.dropoff_site_id)
		await _handoff(duty, true)
		if index == 0:
			var wall := city.get_node("RepairStations/Midtown/BackWall") as StaticBody3D
			game.car.resolve_free_drive_impact(game.car.mass * 14.0, wall, Vector3.FORWARD)
			_key(KEY_J)
			if _check(city.repair_navigation_active, "Repair GPS takes precedence with boxed food"):
				var station := city._repair_destination
				game.car.reset_to(station.bay_pose.translated(Vector3.UP * 0.76))
				await _frames(25)
				game.car.resolve_free_drive_impact(game.car.mass * 14.0, wall, Vector3.FORWARD)
				_key(KEY_F)
				_check(game._repair_remaining > 0.0, "F starts the actual station repair")
				await _frames(190)
				_check(not city.repair_navigation_active and game.car.damage == 0 and game.duty == duty
						and duty.meal.get_parent() == game.car.scooter.box and city.nav_target_pos == duty._target.pos,
						"Repair restores the same boxed order and destination")
		await _handoff(duty, false)
		_check(game._shift_jobs_completed == index + 1 and game.metro_wallet.balance == balance + 8 * (index + 1)
				and city.actors.equivalent_count == TOTALS[tier], "One payment per stop without changing the tier")
		game._physics_process(6.0)
		await _frames(2)
	_check(served.size() == 16 and game.duty.order.phase == Phase.TO_SHOP, "All districts and the next order at tier %d" % tier)
	print("Tier ", tier, " delivered ", served.keys())


func _leave_delivery() -> void:
	var stations := []
	for station in city.elevated_rail.network.stations:
		stations.append(station.id)
	_check(stations == ["west_end", "uptown_park", "central_terminal", "museum_avenue", "east_shore"], "Five original elevated stations in order")
	var hud := game.hud
	for map: String in ScooterSmoke.MAPS:
		_key(KEY_P)
		_tap(hud._pause_maps)
		_tap(hud._pages.free_drive_select.get_node(map))
		await _frames(4)
		_check(game.running and game.track.name == StringName(map) and game.car.vehicle_index == 0 and game.duty == null
				and game.find_children("MealBag", "Node3D", true, false).is_empty(), "Leaving delivery for " + map)
		_key(KEY_P)
		_tap(hud._pause_garage)
		_tap(hud._vehicle, 0.08)
		_tap(hud._metro_duty_button)
		await _frames(5)
	_key(KEY_P)
	_tap(hud._pause_garage)
	_tap(hud._vr_button)
	_check(not game.car.is_scooter and RacingGame.STANDARD_VEHICLE_IDS == ScooterSmoke.VrSmoke.WIRE_VEHICLES,
			"Garage VR retains the standard roster")
	_key(KEY_ESCAPE)
	await _frames(3)
