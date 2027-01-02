extends "res://tests/metro_police_station_smoke.gd"

const FOOD_SIGNS := [
	"METRO CAFE", "RAMEN BAR", "BAKERY", "NOODLE HOUSE", "ROASTERY", "DELI & SUBS", "PIZZA CO.",
	"ESPRESSO", "BISTRO", "RAMEN", "CAFE", "GYOZA", "NOODLES",
]


const Delivery = RacingGame.ScooterPickup
const Phase = Delivery.Phase

var city: City
var _contacts: Array[Node3D] = []
var _bag_id: int
var _last_holder: Node3D
var _tracked_frames := 0


func _verify_city_sites() -> void:
	var sites := City.CityLayout.delivery_sites()
	var shops: Array[Dictionary] = []
	var kinds := {}
	var ids := {}
	var chains := {}
	var signs := city.find_children("IlluminatedBusStopSign", "Node3D", true, false)
	_check(signs.size() == 16, "Every live bus stop contributes its sign to the walk checks")
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	var excluded: Array[RID] = [game.car.get_rid()]
	for vehicle in city.actors.traffic_root.get_children():
		excluded.append(vehicle.get_rid())
	query.exclude = excluded
	for site in sites:
		_check(not ids.has(site.id) and City.CityScenery.delivery_site_open(city, site.id), "%s has a unique, intact entrance" % site.id)
		ids[site.id] = true
		kinds[site.kind] = true
		_verify_walk(site, query, signs)
		if site.kind in ["station", "park"]:
			_check(not site.food and city.has_node(NodePath(site.id)), "%s only accepts dropoffs at its actual entrance" % site.id)
			continue
		var building := city.get_node("CityBuildings/" + String(site.id)) as StaticBody3D
		var lot := City.CityLayout.buildings()[String(site.id).get_slice("_", 1).to_int()]
		var wall := building.to_local(site.facade)
		var face := -1 if lot.sign_face == 0 else 1
		_check(not lot.backdrop and absf(wall.z - face * lot.size.z * 0.5) < 0.05 and absf(wall.x) < lot.size.x * 0.5
			and building.to_local(site.entrance).z * face > lot.size.z * 0.5, "%s faces its real building entrance" % site.id)
		var food_labels: Array[String] = []
		for label: Label3D in building.find_children("*", "Label3D", false, false):
			if label.is_visible_in_tree() and label.text in FOOD_SIGNS:
				food_labels.append(label.text)
		_check(site.food == (not food_labels.is_empty()), "%s matches the live food signs" % site.id)
		if site.food:
			shops.append(site)
			var label := RacingGame.ScooterPickup.shop_label(site)
			_check(site.name in food_labels and label.contains(site.name) and label.contains(site.district),
				"%s identifies its branch and district" % site.id)
			chains.get_or_add(site.name, {})[site.district] = label
	for kind: String in ["residential", "office", "station", "park"]:
		_check(kinds.has(kind), kind + " entrances accept deliveries")
	_check(chains.values().any(func(branches: Dictionary) -> bool: return branches.size() > 1),
		"At least one chain has branches in different districts")
	var coverage := {}
	var destinations := {}
	var valid_pairs := 0
	for shop in shops:
		var pickup := City.Roads.delivery_route(City.CityLayout.SPAWN, shop, Vector3.FORWARD)
		_check(not pickup.is_empty() and _arrives_at_curb(pickup, shop), "Midtown to %s reaches the correct curb" % shop.id)
		for customer in sites:
			var route := City.Roads.delivery_route(shop.bay, customer, shop.forward, true)
			if route.is_empty():
				continue
			var path: PackedVector2Array = route.polyline
			_check(route.distance_m >= 120.0 and shop.pos.distance_to(customer.pos) >= 60.0
				and _arrives_at_curb(route, customer) and path[0].is_equal_approx(shop.pos)
				and path[0].direction_to(path[1]).dot(shop.dir) > 0.88, "Directed delivery %s to %s" % [shop.id, customer.id])
			valid_pairs += 1
			coverage.get_or_add(shop.district, {})[customer.district] = true
			destinations[customer.id] = true
	var districts := City.CityLayout.LOT_PROFILES.keys()
	_check(districts.size() == 16 and destinations.size() == sites.size(), "Every live dropoff is reachable")
	for origin: String in districts:
		var served: Dictionary = coverage.get(origin, {})
		for destination: String in districts:
			_check(served.has(destination), "%s to %s has a dispatchable curb pair" % [origin, destination])
	print("Live delivery shops / dropoffs / valid pairs = %d / %d / %d, design = 70 / 306 / 21174" % [shops.size(), sites.size(), valid_pairs])
	_verify_invalid_legs()


func _arrives_at_curb(route: Dictionary, site: Dictionary) -> bool:
	var path: PackedVector2Array = route.polyline
	return route.valid and path.size() >= 2 and path[-1].is_equal_approx(site.pos) and path[-2].direction_to(path[-1]).dot(site.dir) > 0.88


func _verify_walk(site: Dictionary, query: PhysicsShapeQueryParameters3D, signs: Array[Node]) -> void:
	var edge := City.Roads.edge_by_id(site.edge_id)
	var sample := City.Roads.sample_edge(edge, site.dist_m)
	var side := City.Roads.right_of(site.dir)
	var inset: float = edge.width * 0.5 - side.dot(site.pos - sample.pos)
	var end: Vector3 = site.entrance + site.curb.basis.x * 0.85
	_check(not edge.one_way and edge.width >= 14.0 and inset > 0.0 and inset < 2.5
		and site.dist_m > City.Roads.junction_clearance(edge, true) and edge.length - site.dist_m > City.Roads.junction_clearance(edge, false)
		and City.Roads.district_at(site.pos) == site.district and site.bay.distance_to(site.entrance) <= 10.0,
		"%s has a short, right-side walk outside intersections" % site.id)
	var box := query.shape as BoxShape3D
	var space := game.get_world_3d().direct_space_state
	for bay: bool in [true, false]:
		var center: Vector3 = site.bay if bay else site.bay.lerp(end, 0.5)
		var facing: Vector3 = site.forward if bay else (end - site.bay).slide(Vector3.UP).normalized()
		box.size = Vector3(2.4, 1.8, 4.8) if bay else Vector3(2.5, 1.8, site.bay.distance_to(end) + 0.5)
		query.transform = Transform3D(Basis.looking_at(facing), center + Vector3.UP * 1.1)
		var hits := space.intersect_shape(query, 1)
		if not hits.is_empty():
			_check(false, "%s %s clips %s" % [site.id, "bay" if bay else "walk", hits[0].collider.get_path()])
	for step in 21:
		var point: Vector2 = site.pos.lerp(Vector2(end.x, end.z), step / 20.0)
		var outside: float = side.dot(point - sample.pos) - edge.width * 0.5
		if City.CityLayout.curb_reserved(point) or (outside > 0.1 and City.Roads.distance_to_roads(point).dist_asphalt < -0.05):
			_check(false, "%s crosses a reservation or roadway at %s" % [site.id, point])
			break
	for prop: Dictionary in City.CityLayout.ROADWORK:
		_check(Geometry2D.get_closest_point_to_segment(prop.point, site.pos, Vector2(end.x, end.z)).distance_to(prop.point) > 1.0,
			"%s clears roadwork" % site.id)
	for sign: Node3D in signs:
		_check(Geometry3D.get_closest_point_to_segment(sign.global_position, site.bay, end).distance_to(sign.global_position) > 0.6,
			"%s clears the bus stop sign" % site.id)


func _verify_invalid_legs() -> void:
	var start := Vector3(50.25, 0, 90)
	var short := {"edge_id": "core_e_s__south_mid", "dist_m": 110.0, "pos": Vector2(50.25, 170),
		"bay": Vector3(50.25, 0, 170), "dir": Vector2.DOWN, "forward": Vector3.BACK}
	var opposite := {"edge_id": "core_e_s__south_mid", "dist_m": 30.0, "pos": Vector2(69.75, 90),
		"bay": Vector3(69.75, 0, 90), "dir": Vector2.UP, "forward": Vector3.FORWARD}
	_check(City.Roads.delivery_route(start, short, Vector3.FORWARD).is_empty(), "Wrong-way departure is refused")
	var direct := City.Roads.delivery_route(start, short, Vector3.BACK)
	var detour := City.Roads.delivery_route(start, opposite, Vector3.BACK)
	_check(not direct.is_empty() and direct.distance_m < 120.0 and City.Roads.delivery_route(start, short, Vector3.BACK, true).is_empty(),
		"An 80 m straight separation still fails the minimum road distance")
	_check(not detour.is_empty() and detour.distance_m > 120.0 and City.Roads.delivery_route(start, opposite, Vector3.BACK, true).is_empty(),
		"A long detour cannot qualify a customer 19.5 m across the street")
	short.forward = Vector3.FORWARD
	short.dir = Vector2.UP
	_check(City.Roads.delivery_route(start, short, Vector3.BACK).is_empty(), "Wrong-way curb arrival is refused")
	opposite.edge_id = "unconnected"
	_check(City.Roads.delivery_route(start, opposite, Vector3.BACK).is_empty(), "Disconnected curb is refused")


func _run() -> void:
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = _storage.get_current_dir().path_join("delivery.cfg")
	root.add_child(game)
	await _frames(3)
	game._driving_preferences.values[&"metro_rules"] = 1
	AppLocale.set_mode(AppLocale.LanguageMode.EN)
	_tap(game.hud._vehicle, 0.08)
	await _frames(3)
	_tap(game.hud._metro_duty_button)
	await _frames(25)
	city = game.track as City
	if _check(game.running and game.metro_rules_active and game.duty is Delivery and game.car.grounded, "Delivery starts through Metro Duty"):
		_verify_city_sites()
		_verify_first_route()
		_verify_route_updates()
		_verify_circle_departures()
		_verify_deferred_district()
		await _full_shift()
		_verify_redispatch_heading()
		await _collapse_during_handoff()
		await _collapse_after_contact()
		await _replacement_distance()
		await _interruptions()
		await _rules_off()
	Driver.release()
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro delivery %s: %d checks, %d failures" % [DisplayServer.get_name(), checks, failures])
	quit(int(failures > 0))


func _verify_first_route() -> void:
	var duty := game.duty as Delivery
	var shop := duty.dispatch.sites[duty.order.pickup_site_id]
	var destination := duty.dispatch.sites[duty.order.dropoff_site_id]
	var pickup := city.active_route
	var delivery := City.Roads.delivery_route(shop.bay, destination, shop.forward, true)
	_check(city.district_at(Vector2(game.car.position.x, game.car.position.z)) == "Midtown Strip"
		and city.nav_target_name == "ROASTERY · Midtown Strip" and destination.district == "Harborfront"
		and _arrives_at_curb(pickup, shop) and _arrives_at_curb(delivery, destination)
		and absf(pickup.distance_m - 225.0) < 2 and absf(delivery.distance_m - 185.0) < 2, "Opening GPS and delivery both take the short directed route")
	print("Midtown Strip -> ROASTERY -> Harborfront %.2f / %.2f m" % [pickup.distance_m, delivery.distance_m])


func _verify_route_updates() -> void:
	var start := Vector3(50.25, 0, 90)
	var shop := game.duty.dispatch.sites[game.duty.order.pickup_site_id] as Dictionary
	for point: Vector3 in [start, Vector3.ZERO]:
		city.invalidate_route()
		var state := city.step_navigation(point, Vector3.FORWARD, 0.0)
		_check(state.polyline.is_empty() and City.Roads.delivery_route(point, shop, Vector3.FORWARD).is_empty(),
			"A wrong-way or disconnected departure cannot jump to the road from %s" % point)
	city.invalidate_route()
	city.step_navigation(start, Vector3.BACK, 0.0)
	var original := city.active_route
	_check(original.valid and original.polyline[0].is_equal_approx(Vector2(start.x, start.z))
		and original.polyline[0].direction_to(original.polyline[1]).dot(Vector2.DOWN) > 0.99,
		"A southbound start follows the actual scooter heading on its own side")
	city.invalidate_route()
	city.step_navigation(City.CityLayout.SPAWN, Vector3.FORWARD, 0.0)
	original = city.active_route
	var off_route := Vector3(-57.6, 0, 112)
	_check(City.Roads.analyze_maneuver(original, Vector2(off_route.x, off_route.z), Vector2.UP).off_route_m > City.OFF_ROUTE_DISTANCE,
		"GPS test moves outside the route corridor")
	for frame in 14:
		city.step_navigation(off_route, Vector3.FORWARD, 1.0 / 60.0)
		_check(is_same(original, city.active_route), "Off-route GPS reuses the path before the 250 ms interval expires")
	city.step_navigation(off_route, Vector3.FORWARD, 1.0 / 60.0)
	_check(not is_same(original, city.active_route) and city.active_route.valid
		and city.active_route.polyline[0].is_equal_approx(Vector2(off_route.x, off_route.z)), "Off-route GPS recomputes after 250 ms")
	city.invalidate_route()
	city.step_navigation(Vector3.ZERO, Vector3.FORWARD, 0.0)
	var rejected := city.active_route
	city.step_navigation(off_route, Vector3.FORWARD, 1.0 / 60.0)
	_check(not rejected.valid and is_same(rejected, city.active_route), "An invalid start also respects the GPS retry interval")
	city.invalidate_route()
	city.step_navigation(game.car.global_position, -game.car.global_basis.z, 0.0)


func _verify_circle_departures() -> void:
	var edge := City.Roads.edge_by_id("circle_0__circle_1")
	var sample := City.Roads.sample_edge(edge, edge.length * 0.5)
	var heading := Vector3(sample.dir.x, 0, sample.dir.y)
	for offset: float in [-3.0, 3.0]:
		var point: Vector2 = sample.pos + sample.right * offset
		var origin := Vector3(point.x, 0.76, point.y)
		var dispatch := Delivery.Dispatch.new()
		_check(dispatch.next_order(city, origin, -heading) == null, "Civic Circle rejects reverse travel in either lane")
		var order := dispatch.next_order(city, origin, heading)
		city.invalidate_route()
		var gps := city.step_navigation(origin, heading, 0)
		var path: PackedVector2Array = gps.polyline
		_check(order != null and path.size() > 1 and path[0].is_equal_approx(point)
			and path[0].direction_to(path[1]).dot(sample.dir) >= City.Roads.TURN_ALIGNMENT
			and path[-1].is_equal_approx(dispatch.sites[order.pickup_site_id].pos),
			"Civic Circle dispatch and GPS start in the actual %.1f m lane" % offset)
	city.invalidate_route()
	city.step_navigation(game.car.global_position, -game.car.global_basis.z, 0.0)


func _verify_deferred_district() -> void:
	var dispatch := Delivery.Dispatch.new()
	var unavailable := "North Heights"
	var buildings: Array[Node] = []
	for site: Dictionary in dispatch.destinations[unavailable]:
		var building := city.get_node("CityBuildings/" + String(site.id))
		building.damage_stage = 3
		buildings.append(building)
	var origin := game.car.global_position
	var heading := -game.car.global_basis.z
	var served: Array[String] = []
	for index in 16:
		var order := dispatch.next_order(city, origin, heading)
		if not _check(order != null, "Dispatch continues while North Heights is unavailable"):
			break
		var site := dispatch.sites[order.dropoff_site_id]
		_check(site.district != unavailable and (index == 15 or site.district not in served),
			"Each open district is served before any repeat")
		served.append(site.district)
		origin = site.bay
		heading = site.forward
	for building in buildings:
		building.reset()
	var resumed := dispatch.next_order(city, origin, heading)
	_check(served.size() == 16 and resumed != null and dispatch.sites[resumed.dropoff_site_id].district == unavailable,
		"After natural exhaustion and refill, the restored district is served next")


func _negative_controls(duty: Delivery) -> void:
	var player := game.car
	var before := duty.order.phase
	var parked := player.global_transform
	var right := parked.basis.x
	var site := duty.dispatch.sites[duty.order.pickup_site_id if before == Phase.TO_SHOP else duty.order.dropoff_site_id]
	var edge := City.Roads.edge_by_id(site.edge_id)
	for displacement: Vector3 in [-right * (edge.width - 2.5), Vector3.UP * 10, Vector3.DOWN * 10, parked.basis.z * 3.2, parked.basis.z * 2.0]:
		player.global_position = parked.origin + displacement
		_key(KEY_F)
		_check(duty.order.phase == before and not player.freeze, "Other side, level and outside-bay stops cannot work at %s" % displacement)
	player.global_transform = parked.rotated_local(Vector3.UP, PI)
	_key(KEY_F)
	_check(duty.order.phase == before, "Wrong-way parking is rejected")
	var next_site := duty.dispatch.sites[duty.order.dropoff_site_id if before == Phase.TO_SHOP else duty.order.pickup_site_id]
	for yaw: float in [28.0, -28.0, 30.0, -30.0]:
		player.global_transform = parked.rotated_local(Vector3.UP, deg_to_rad(yaw))
		duty.advance(0, player, 0)
		var route := City.Roads.delivery_route(player.global_position, next_site, -player.global_basis.z)
		if absf(yaw) == 28.0:
			_check(not duty.action_label.is_empty() and not route.is_empty() and _arrives_at_curb(route, next_site),
				"Parking at %.0f degrees permits a directed departure at %s" % [yaw, Phase.keys()[before]])
		else:
			_key(KEY_F)
			_check(route.is_empty() and duty.action_label.is_empty() and duty.order.phase == before and not player.freeze,
				"Parking at %.0f degrees cannot start work at %s" % [yaw, Phase.keys()[before]])
	player.global_transform = parked
	player.grounded = false
	_key(KEY_F)
	_check(duty.order.phase == before, "Airborne scooter cannot work")
	player.grounded = true
	for motion: Vector2 in [Vector2(0.9, 0), Vector2(0.917, 1), Vector2(0, 1), Vector2(0, -1), Vector2(1.116, 0), Vector2(21.6, 0)]:
		player.linear_velocity = -parked.basis.z * motion.x / 3.6
		player.set_controls(0, motion.y, 0)
		duty.advance(0, player, 0)
		_key(KEY_F)
		_check(duty.order.phase == before and not player.freeze and duty.action_label.is_empty(),
			"Reject %.3f km/h and signed drive %.1f at %s" % [motion.x, motion.y, Phase.keys()[before]])
	player.set_controls(0, 0, 0)
	player.linear_velocity = Vector3.ZERO
	_key(KEY_B)
	_check(duty.order.phase == before and not player.freeze, "Horn never works the delivery")


func _one_bag(holder: Node3D) -> bool:
	var bags := game.find_children("MealBag", "Node3D", true, false)
	return bags.size() == 1 and bags[0].get_instance_id() == _bag_id and bags[0].get_parent() == holder


func _track_bag() -> void:
	_tracked_frames += 1
	_last_holder = _contacts.back()
	_check(_one_bag(_last_holder), "Frame %d has one original meal on the last contact holder" % _tracked_frames)


func _contact(previous: Node3D, holder: Node3D) -> void:
	var bike := game.car.scooter
	var duty := game.duty as Delivery
	var expected := [duty.clerk_hand, bike.meal_hand, bike.box, bike.meal_hand, duty.customer_hand]
	var source := bike.box.to_global(bike.BOX_HANDLE) if previous == bike.box else previous.global_position
	var target := bike.box.to_global(bike.BOX_HANDLE) if holder == bike.box else holder.global_position
	_check(previous == _last_holder and previous == _contacts.back() and holder == expected[_contacts.size()] and _one_bag(holder)
		and source.distance_to(target) < 0.001 and duty.meal.global_position.distance_to(source) < 0.001,
		"Exactly one bag changes holder at physical contact %s -> %s" % [previous.name, holder.name])
	_contacts.append(holder)


func _in_camera(part: Node3D) -> bool:
	var camera := game.camera
	return part.is_visible_in_tree() and not camera.is_position_behind(part.global_position) and root.get_visible_rect().has_point(camera.unproject_position(part.global_position))


func _watch_handoff(duty: Delivery, pickup: bool) -> void:
	var bike := game.car.scooter
	var rider := bike.rider
	var before := game.car.global_transform
	var target := city.nav_target_pos
	var working := Phase.COLLECTING if pickup else Phase.HANDING_OVER
	var paused := false
	var lid_opened := false
	var full_view := true
	var held := true
	var snapshot := false
	var walked := false
	var hand := duty.clerk_hand if pickup else duty.customer_hand
	var helmet := rider.find_child("Helmet", true, false) as Node3D
	var foot := rider.get_node("RightFoot") as Node3D
	var original_view := game.camera.global_transform
	_check(game.camera_mode == 0 and not game.car.visible and game.hud._work_button.is_visible_in_tree(), "Start in first person with one work action")
	if pickup:
		_key(KEY_F)
	else:
		_tap(game.hud._work_button)
	if not _check(duty.order.phase == working and bike.handoff_active and game.car.freeze, "Work locks the scooter"):
		return
	for frame in 1150:
		await process_frame
		if not bike.handoff_active:
			break
		var holder := _contacts.back() as Node3D
		held = held and duty.order.phase == working and game.car.freeze and before.is_equal_approx(game.car.global_transform)
		held = held and city.nav_target_pos == target and city.actors._traffic_focus == game.car and not game.hud._work_button.is_visible_in_tree()
		if frame > 1:
			full_view = full_view and _in_camera(helmet) and _in_camera(foot) and _in_camera(bike.box) and _in_camera(hand)
		if not snapshot and holder == (bike.meal_hand if pickup else duty.customer_hand) and DisplayServer.get_name() != "headless":
			snapshot = true
			await RenderingServer.frame_post_draw
			var scene := "pickup" if pickup else "handover"
			_check(root.get_texture().get_image().save_png("/tmp/wtfc08-" + scene + ".png") == OK, "Rendered " + scene)
		if frame % 5 == 0:
			_key(KEY_F)
		if bike.lid.rotation.x > 1.35:
			lid_opened = true
			Input.action_press("accelerate")
		if rider.global_position.distance_to(before.origin) > 2:
			walked = walked or (before.basis.x.dot(rider.global_position - before.origin) > 1.5 and absf(bike.kickstand.rotation.x) < 0.01)
			if not paused and holder == bike.meal_hand:
				paused = true
				_key(KEY_P)
				var pose := rider.global_transform
				var stride := foot.global_transform
				var handle := duty.meal.global_transform
				for tick in 8:
					_key(KEY_F)
					await process_frame
					_check(not game.running and duty.order.phase == working and _one_bag(holder) and pose.is_equal_approx(rider.global_transform)
						and stride.is_equal_approx(foot.global_transform) and handle.is_equal_approx(duty.meal.global_transform), "Pause freezes gait and the carried meal")
				_key(KEY_P)
				_check(game.running and game.car.freeze, "Resume continues the same walk")
	_check(held and paused and walked and lid_opened and full_view, "Single holder, focus, GPS, lock, pause and visible side-rear walk %s" % [str([held, paused, walked, lid_opened, full_view])])
	_check(_contacts.size() == (3 if pickup else 5) and _one_bag(bike.box if pickup else duty.customer_hand)
		and duty.order.phase == (Phase.TO_CUSTOMER if pickup else Phase.COMPLETE)
		and bike.rider.get_parent() == bike.body and is_zero_approx(bike.lid.rotation.x) and not game.car.freeze, "Remount with closed lid advances exactly once")
	await _frames(12)
	_check(game.camera_mode == 0 and not game.car.visible and game.camera.global_transform.is_equal_approx(original_view)
		and game.car.speed_kph < 0.1 and game._wait_for_pedals and game.hud._accelerator.is_visible_in_tree(), "First-person view and controls return with stale GO latched")
	Driver.release()
	await _frames(3)
	_check(not game._wait_for_pedals, "Releasing stale GO enables riding again")


func _quick_handoff(duty: Delivery, pickup: bool) -> bool:
	await _park(duty.bay)
	_key(KEY_F)
	if not _check(game.car.freeze and duty.order.phase == (Phase.COLLECTING if pickup else Phase.HANDING_OVER),
		"Valid curb accepts one work press at %s in %s" % [duty.bay.position, duty.district]):
		return false
	game._physics_process(20.0)
	return _check(not game.car.freeze and duty.order.phase == (Phase.TO_CUSTOMER if pickup else Phase.COMPLETE)
		and duty.meal.get_parent() == (game.car.scooter.box if pickup else duty.customer_hand), "Timed contacts survive long physics steps")


func _full_shift() -> void:
	var duty := game.duty as Delivery
	var wallet := game.metro_wallet
	var start := wallet.balance
	var first := duty.order
	var customer := duty.dispatch.sites[first.dropoff_site_id]
	_bag_id = duty.meal.get_instance_id()
	_contacts.append(duty.clerk_hand)
	physics_frame.connect(_track_bag)
	_check(_one_bag(duty.clerk_hand) and duty.clerk.is_visible_in_tree() and duty.customer.is_visible_in_tree(), "Only the clerk holds the meal while the customer waits")
	duty.advance(7200.0, game.car, 0)
	_check(duty.order == first and first.phase == Phase.TO_SHOP, "A long traffic delay cannot expire a pickup")
	game.car.reset_to(Transform3D(Basis.looking_at(customer.forward), customer.bay + Vector3.UP * 0.76))
	await _frames(25)
	_key(KEY_F)
	_check(first.phase == Phase.TO_SHOP and _one_bag(duty.clerk_hand), "Stopping at the customer first cannot deliver an empty box")
	if game.camera_mode != 0:
		_key(KEY_C)
	game.car.scooter.meal_contact.connect(_contact)
	for pickup: bool in [true, false]:
		await _park(duty.bay)
		_negative_controls(duty)
		await _frames(3)
		await _watch_handoff(duty, pickup)
		if pickup:
			duty.advance(7200.0, game.car, 0)
			_check(first.phase == Phase.TO_CUSTOMER and city.nav_target_pos == customer.pos and _arrives_at_curb(city.active_route, customer)
				and wallet.balance == start, "Only the sealed meal changes GPS, without timeout or early payment")
	game.car.scooter.meal_contact.disconnect(_contact)
	physics_frame.disconnect(_track_bag)
	print("Tracked meal ", _bag_id, " for ", _tracked_frames, " physics frames across ", _contacts.size() - 1, " contacts")
	for repeat in 9:
		_key(KEY_F)
	_check(game._shift_wait > 0.0 and game._shift_wait <= 6.0 and city.nav_target_name.is_empty() and _one_bag(duty.customer_hand)
		and wallet.balance == start + 8 and Wallet.new(game.record_path).balance == start + 8 and game._shift_jobs_completed == 1,
		"One completed order pays exactly $8 once and survives a wallet reload")
	var districts := [duty.district]
	for index in range(1, 16):
		var before := game.car.global_position
		var old_meal := duty.meal.get_instance_id()
		if index == 1:
			await _next_order(duty)
		else:
			game._physics_process(6.0)
		if not _check(game.duty != duty and game.duty is Delivery and game.duty.order != null, "Next delivery arrives in place"):
			return
		duty = game.duty
		_check(duty.district not in districts and game.car.global_position.distance_to(before) < 0.25 and not is_instance_id_valid(old_meal)
			and duty.order.phase == Phase.TO_SHOP and duty.meal.get_parent() == duty.clerk_hand, "Fresh order, fresh meal and no teleport to " + duty.district)
		districts.append(duty.district)
		if not await _quick_handoff(duty, true) or not await _quick_handoff(duty, false):
			return
		_check(game._shift_wait >= 3.0 and game._shift_wait <= 6.0 and game._shift_jobs_completed == index + 1
			and wallet.balance == start + 8 * (index + 1), "Each order has a 3–6 second dispatch interval and one payment")
	_check(districts.size() == 16 and duty.dispatch.remaining.is_empty(), "Sixteen consecutive completions consume the entire shuffle bag")
	print("Completed district rotation ", districts)


func _collapse(id: StringName) -> void:
	var building := city.get_node("CityBuildings/" + String(id))
	building.apply_crash_impact(150000.0, Vector3.FORWARD, building.global_position + Vector3.BACK)
	await _frames(3)
	_check(building.damage_stage == 3 and not City.CityScenery.delivery_site_open(city, id), "Collapsed building leaves the live registry")


func _verify_redispatch_heading() -> void:
	var start := Vector3(50.25, 0.76, 90)
	for origin: Vector3 in [start, Vector3(0, 0.76, 0)]:
		game.car.reset_to(Transform3D(Basis.IDENTITY, origin))
		game._physics_process(6.1)
		_check(game.duty.order == null and city.nav_target_name.is_empty() and game._shift_wait > 0
			and game.find_children("MealBag", "Node3D", true, false).is_empty(),
			"Invalid departure at %s cannot create an order, GPS or bag" % origin)
	game.car.reset_to(Transform3D(Basis.looking_at(Vector3.BACK), start))
	game._physics_process(6.1)
	var state := city.step_navigation(start, Vector3.BACK, 0)
	_check(game.duty.order != null and state.polyline.size() > 1 and state.polyline[0].is_equal_approx(Vector2(50.25, 90))
		and state.polyline[0].direction_to(state.polyline[1]).dot(Vector2.DOWN) > 0.99,
		"Turning the scooter south resumes dispatch from the correct lane")


func _collapse_during_handoff() -> void:
	game.restart_run()
	await _frames(25)
	var duty := game.duty as Delivery
	var bike := game.car.scooter
	var order := duty.order
	var balance := game.metro_wallet.balance
	var income := game.metro_wallet.last_income_id
	var district := duty.district
	_bag_id = duty.meal.get_instance_id()
	for elapsed: float in [1.5, 4.5, 2.133]:
		var pickup := order.phase == Phase.TO_SHOP
		var old_site := order.pickup_site_id if pickup else order.dropoff_site_id
		await _park(duty.bay)
		_key(KEY_F)
		game._physics_process(elapsed)
		if not _check(bike.handoff_active and order.phase == (Phase.COLLECTING if pickup else Phase.HANDING_OVER)
			and _one_bag(duty.clerk_hand if pickup else bike.meal_hand), "Collapse before entrance contact at %.3f s" % elapsed):
			return
		if elapsed == 2.133:
			_check(bike.lid.rotation.x > 1.35 and bike.meal_hand.global_position.distance_to(bike.box.to_global(bike.BOX_HANDLE)) < 0.001,
				"At 2.133 s the rider holds the original meal at the open box")
		var transfers: Array[Node3D] = []
		var record := func(previous: Node3D, holder: Node3D) -> void:
			transfers.append(holder)
			_check(not pickup and previous == bike.meal_hand and holder == bike.box and _one_bag(bike.box)
				and previous.global_position.distance_to(bike.box.to_global(bike.BOX_HANDLE)) < 0.001, "Interrupted delivery reboxes at hand contact")
		bike.meal_contact.connect(record)
		await _collapse(old_site)
		if elapsed == 2.133:
			_check(transfers == [bike.box] and _one_bag(bike.box) and bike.lid.rotation.x > 1.35,
				"Reversal during box contact reboxes the same meal before the lid closes")
		for frame in 360:
			if not bike.handoff_active:
				break
			_check(game.car.freeze and _one_bag(duty.clerk_hand if pickup else (bike.meal_hand if transfers.is_empty() else bike.box)),
				"Aborting a handoff keeps the parked scooter and original bag")
			if frame % 10 == 0:
				_key(KEY_F)
			await physics_frame
		bike.meal_contact.disconnect(record)
		await _frames(3)
		var new_site := order.pickup_site_id if pickup else order.dropoff_site_id
		var target := duty.dispatch.sites[new_site]
		_check(game.duty == duty and duty.order == order and new_site != old_site and City.CityScenery.delivery_site_open(city, new_site)
			and city.nav_target_pos == target.pos and _arrives_at_curb(city.active_route, target)
			and order.phase == (Phase.TO_SHOP if pickup else Phase.TO_CUSTOMER) and not game.car.freeze
			and not bike.handoff_active and bike.rider.get_parent() == bike.body and is_zero_approx(bike.lid.rotation.x)
			and city.actors._traffic_focus == null, "Interrupted walk remounts and reroutes to a valid curb")
		_check(game.metro_wallet.balance == balance and game.metro_wallet.last_income_id == income
			and game._shift_jobs_completed == 0 and game._shift_wait == 0, "No income or completion before a valid handoff")
		if pickup:
			_check(transfers.is_empty() and _one_bag(duty.clerk_hand) and target.food, "The replacement shop still holds the uncollected meal")
			if not await _quick_handoff(duty, true):
				return
		else:
			_check(transfers == [bike.box] and _one_bag(bike.box) and not duty.meal.visible
				and target.district == district and duty.customer.is_visible_in_tree(), "The same boxed meal goes to a safe entrance in the same district")
	if not await _quick_handoff(duty, false):
		return
	_key(KEY_F)
	_check(order.phase == Phase.COMPLETE and _one_bag(duty.customer_hand) and game._shift_jobs_completed == 1
		and game.metro_wallet.balance == balance + 8 and Wallet.new(game.record_path).balance == balance + 8,
		"The relocated customer receives the original bag and pays exactly once")


func _collapse_after_contact() -> void:
	game.restart_run()
	await _frames(25)
	var duty := game.duty as Delivery
	var order := duty.order
	var balance := game.metro_wallet.balance
	_bag_id = duty.meal.get_instance_id()
	for pickup: bool in [true, false]:
		await _park(duty.bay)
		_key(KEY_F)
		var holder := game.car.scooter.meal_hand if pickup else duty.customer_hand
		for step in 120:
			if duty.meal.get_parent() == holder:
				break
			game._physics_process(0.1)
		if not _check(duty.park_lock and _one_bag(holder), "Contact precedes the collapse while the rider is still dismounted"):
			return
		await _collapse(order.pickup_site_id if pickup else order.dropoff_site_id)
		_check(game.metro_wallet.balance == balance, "Handoff does not settle before remount")
		game._physics_process(20.0)
		_check(order.phase == (Phase.TO_CUSTOMER if pickup else Phase.COMPLETE)
			and _one_bag(game.car.scooter.box if pickup else duty.customer_hand), "Collapse after contact cannot undo the transfer")
	_check(game._shift_jobs_completed == 1 and game.metro_wallet.balance == balance + 8, "A received meal still settles once")


func _replacement_distance() -> void:
	game.restart_run()
	await _frames(25)
	var duty := game.duty as Delivery
	var order := duty.order
	var shop := duty.dispatch.sites[order.pickup_site_id]
	var original := duty.dispatch.sites[&"CityBuilding_016"]
	var across := duty.dispatch.sites[&"CityBuilding_009"]
	_check(shop.id == &"CityBuilding_010" and not City.Roads.delivery_route(shop.bay, original, shop.forward, true).is_empty()
		and absf(shop.bay.distance_to(across.bay) - 15.5) < 0.01, "Midtown fixture has a valid first customer and a too-close alternative")
	order.dropoff_site_id = original.id
	duty.district = original.district
	if not await _quick_handoff(duty, true):
		return
	var bag_id := duty.meal.get_instance_id()
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(50.25, 0.76, 90)))
	await _frames(25)
	await _collapse(original.id)
	_check(order.dropoff_site_id == original.id and city.nav_target_name.is_empty()
		and duty.meal.get_parent() == game.car.scooter.box, "An illegal departure cannot reroute the boxed order")
	game.car.reset_to(Transform3D(Basis.looking_at(original.forward), original.bay + Vector3.UP * 0.76))
	await _frames(25)
	game._physics_process(3.1)
	var replacement := duty.dispatch.sites[order.dropoff_site_id]
	var route := City.Roads.delivery_route(shop.bay, replacement, shop.forward)
	var current := City.Roads.delivery_route(game.car.position, replacement, -game.car.global_basis.z)
	_check(replacement.id != original.id and replacement.id != across.id and replacement.district == original.district
		and shop.bay.distance_to(replacement.bay) >= 60 and not route.is_empty() and route.distance_m >= 120
		and not current.is_empty() and _arrives_at_curb(current, replacement) and city.nav_target_pos == replacement.pos
		and duty.meal.get_instance_id() == bag_id and duty.meal.get_parent() == game.car.scooter.box,
		"Replacement customer satisfies both original delivery thresholds and the current directed approach")


func _interruptions() -> void:
	_key(KEY_R)
	await _frames(25)
	var duty := game.duty as Delivery
	var wallet := game.metro_wallet
	var balance := wallet.balance
	var income := wallet.last_income_id
	var order := duty.order
	var old_id := order.pickup_site_id
	var original := city.nav_target_pos
	await _collapse(old_id)
	_check(order.pickup_site_id != old_id and city.nav_target_pos != original and duty.clerk.is_visible_in_tree()
		and duty.meal.get_parent() == duty.clerk_hand and City.CityScenery.delivery_site_open(city, order.pickup_site_id),
		"A destroyed shop is replaced by a live storefront with the same order")
	if not await _quick_handoff(duty, true):
		return
	var bag := duty.meal
	var boxed_id := bag.get_instance_id()
	var destination := city.nav_target_pos
	var customer := duty.customer
	var old_position := customer.global_position
	var district := duty.district
	_damage(0.45)
	_key(KEY_J)
	await _frames(3)
	_check(city.repair_navigation_active and city.nav_target_pos != destination and bag.get_parent() == game.car.scooter.box, "Repair navigation preserves the sealed box")
	_key(KEY_J)
	await _frames(3)
	_check(not city.repair_navigation_active and city.nav_target_pos == destination and duty.order == order and bag.get_instance_id() == boxed_id
		and _arrives_at_curb(city.active_route, duty.dispatch.sites[order.dropoff_site_id]), "Cancel repair restores the same directed curb, order and bag")
	_key(KEY_J)
	var repair: Dictionary = city._repair_destination
	game.car.reset_to(repair.bay_pose.translated(Vector3.UP * 0.76))
	await _frames(30)
	_damage(0.45)
	_key(KEY_F)
	_check(game._repair_remaining > 0.0 and game.car.freeze, "Work starts a real repair at the detour")
	await _frames(190)
	_check(not city.repair_navigation_active and game.car.damage == 0 and city.nav_target_pos == destination and game.duty == duty
		and duty.order == order and order.phase == Phase.TO_CUSTOMER and bag.get_instance_id() == boxed_id and bag.get_parent() == game.car.scooter.box,
		"Finishing repair restores the customer and same boxed meal")
	var path: PackedVector2Array = city.active_route.polyline
	_check(path.size() >= 3 and path[0].is_equal_approx(Vector2(game.car.position.x, game.car.position.z))
		and path[1].is_equal_approx(repair.entrance) and path[2].is_equal_approx(repair.pos),
		"Repair GPS connects the actual parking space to its driveway and curb")
	old_id = order.dropoff_site_id
	await _collapse(old_id)
	_check(order.dropoff_site_id != old_id and city.nav_target_pos != destination and city.district_at(city.nav_target_pos) == district
		and customer.is_visible_in_tree() and customer.global_position != old_position and bag.get_instance_id() == boxed_id and bag.get_parent() == game.car.scooter.box,
		"After boxing, a collapse moves the waiting customer to safety in the same district")
	await _park(duty.bay)
	duty.meal.reparent(duty.clerk_hand)
	_key(KEY_F)
	_check(order.phase == Phase.TO_CUSTOMER and not game.car.freeze, "An empty box cannot start delivery")
	duty.meal.reparent(game.car.scooter.box)
	var clerk := duty.clerk
	_key(KEY_R)
	await _frames(25)
	_check(not is_instance_valid(clerk) and not is_instance_valid(customer) and not is_instance_id_valid(boxed_id)
		and game.duty.order.id != order.id and game.duty.order.phase == Phase.TO_SHOP and game._shift_jobs_completed == 0
		and wallet.balance == balance and wallet.last_income_id == income and city.nav_target_name == "ROASTERY · Midtown Strip"
		and game.find_children("MealBag", "Node3D", true, false).size() == 1, "Restart clears old GPS, people and boxed meal without payment")
	duty = game.duty
	if not await _quick_handoff(duty, true):
		return
	await _frames(4)
	if await _escort(2, 1):
		_check(wallet.last_income_id == income and game.duty == null and city.nav_target_name.is_empty()
			and game.find_children("DeliveryClerk", "Node3D", true, false).is_empty()
			and game.find_children("WaitingCustomer", "Node3D", true, false).is_empty()
			and game.find_children("MealBag", "Node3D", true, false).is_empty(), "Police escort clears all delivery objects without income")


func _rules_off() -> void:
	game._driving_preferences.values[&"metro_rules"] = 0
	game.restart_run()
	await _frames(25)
	var wallet := game.metro_wallet
	var balance := wallet.balance
	var income := wallet.last_income_id
	var duty := game.duty as Delivery
	if not await _ride_to_curb(duty, true) or not await _ride_to_curb(duty, false):
		return
	_check(not game.metro_rules_active and game._shift_jobs_completed == 1 and wallet.balance == balance and wallet.last_income_id == income
		and Wallet.new(game.record_path).balance == balance, "Rules off counts completion without changing the wallet")


func _ride_to_curb(duty: Delivery, pickup: bool) -> bool:
	var reached := await _ride_scooter_gps(duty.bay)
	_key(KEY_F)
	if not _check(reached and game.car.freeze and duty.order.phase == (Phase.COLLECTING if pickup else Phase.HANDING_OVER), "Riding the GPS reaches the correct curb"):
		return false
	game._physics_process(20.0)
	await _frames(4)
	return true
