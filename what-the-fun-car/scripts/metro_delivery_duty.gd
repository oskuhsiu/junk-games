extends "res://scripts/fleet_duty.gd"

const TITLE := "Meal Delivery"
const BAY_SIZE := Vector2(2.4, 4.8)
const FIRST_SHOP := &"CityBuilding_010"
const FIRST_CUSTOMER := &"CityBuilding_019"
const FESTIVAL_MAIN := &"CityBuilding_050"
const FESTIVAL_SIDE := &"CityBuilding_024"
const REGATTA_STALL := &"CityBuilding_072"
const MAIN_LABEL := "Main · Short & busy"
const SIDE_LABEL := "Side · Long & quiet"
const SIDE_COLOR := Color("4fe5ce")
const MEETING_RADIUS := 55.0

enum Phase { TO_SHOP, COLLECTING, TO_CUSTOMER, HANDING_OVER, COMPLETE }


class DeliveryOrder:
	var id := get_instance_id()
	var pickup_site_id: StringName
	var dropoff_site_id: StringName
	var event: StringName
	var alternate_site_id: StringName
	var phase := Phase.TO_SHOP

	func _init(shop: StringName, customer: StringName, occasion := &"") -> void:
		pickup_site_id = shop
		dropoff_site_id = customer
		event = occasion
		if event == &"lantern_festival":
			alternate_site_id = FESTIVAL_SIDE

	func begin_handoff() -> void:
		assert(phase == Phase.TO_SHOP or phase == Phase.TO_CUSTOMER)
		phase = Phase.COLLECTING if phase == Phase.TO_SHOP else Phase.HANDING_OVER

	func remount(transferred: bool) -> void:
		assert(phase == Phase.COLLECTING or phase == Phase.HANDING_OVER)
		if phase == Phase.COLLECTING:
			phase = Phase.TO_CUSTOMER if transferred else Phase.TO_SHOP
		else:
			phase = Phase.COMPLETE if transferred else Phase.TO_CUSTOMER


class Dispatch:
	var sites: Dictionary[StringName, Dictionary]
	var shops: Array[Dictionary] = []
	var destinations: Dictionary[String, Array]
	var remaining: Array[String] = []
	var first := true

	func _init() -> void:
		for site in MetroMap.CityLayout.delivery_sites():
			sites[site.id] = site
			destinations.get_or_add(site.district, []).append(site)
			if site.food:
				shops.append(site)

	func next_order(city: MetroMap, origin: Vector3, forward: Vector3) -> DeliveryOrder:
		var start := MetroMap.Roads.delivery_start(origin, forward)
		if start.is_empty():
			return null
		if remaining.is_empty():
			remaining.assign(destinations.keys())
			remaining.shuffle()
		shops.shuffle()
		if first:
			remaining.erase("Harborfront")
			remaining.push_front("Harborfront")
			shops.erase(sites[FIRST_SHOP])
			shops.push_front(sites[FIRST_SHOP])
			var harbor := destinations["Harborfront"]
			harbor.erase(sites[FIRST_CUSTOMER])
			harbor.push_front(sites[FIRST_CUSTOMER])
		var order := _try_districts(city, start, remaining)
		if order == null and remaining.size() < destinations.size():
			var available: Array[String] = []
			for district_name in destinations:
				if district_name not in remaining:
					available.append(district_name)
			available.shuffle()
			remaining.append_array(available)
			order = _try_districts(city, start, available)
		return order

	func _try_districts(city: MetroMap, start: Dictionary, districts: Array[String]) -> DeliveryOrder:
		for district_name in districts:
			var candidates := destinations[district_name]
			if not first:
				candidates.shuffle()
			var event := &"" if first else city.events.delivery_event(district_name)
			var pair := find_event_pair(city, start, event)
			if pair.is_empty():
				event = &""
				pair = find_pair(city, start, candidates)
			if not pair.is_empty():
				remaining.erase(district_name)
				first = false
				return DeliveryOrder.new(pair.shop.id, pair.customer.id, event)
		return null

	func find_event_pair(city: MetroMap, start: Dictionary, event: StringName) -> Dictionary:
		if event == &"harbor_soup":
			return find_pair(city, start, [sites[REGATTA_STALL]])
		if event == &"lantern_festival" and MetroMap.CityScenery.delivery_site_open(city, FESTIVAL_SIDE):
			return find_pair(city, start, [sites[FESTIVAL_MAIN]], sites[FESTIVAL_SIDE])
		return {}

	func find_pair(city: MetroMap, start: Dictionary, candidates: Array, alternate := {}) -> Dictionary:
		var open: Array[Dictionary] = []
		for site: Dictionary in candidates:
			if MetroMap.CityScenery.delivery_site_open(city, site.id):
				open.append(site)
		if open.is_empty():
			return {}
		var need_exact := not alternate.is_empty()
		for shop in shops:
			if not MetroMap.CityScenery.delivery_site_open(city, shop.id):
				continue
			var chosen: Dictionary
			for customer in open:
				var distance := MetroMap.Roads.delivery_pair_distance(shop, customer, need_exact)
				if distance < 0.0:
					continue
				if need_exact:
					var side := MetroMap.Roads.delivery_pair_distance(shop, alternate, true)
					if side < 0.0 or side <= distance:
						continue
				chosen = customer
				break
			if chosen.is_empty():
				continue
			if not MetroMap.Roads.delivery_reachable_from(start, shop):
				continue
			return {"shop": shop, "customer": chosen}
		return {}


var dispatch: Dispatch
var order: DeliveryOrder
var bay: Node3D
var other_bay: Node3D
var soup_stain: Node3D
var door: Node3D
var counter: Vector3
var clerk: Node3D
var customer: Node3D
var clerk_hand: Node3D
var customer_hand: Node3D
var meal: Node3D
var _city: MetroMap
var _player: ArcadeCar
var _target: Dictionary
var _retry_in := 0.0


func _init(player: ArcadeCar, shift := Dispatch.new()) -> void:
	_player = player
	dispatch = shift


static func shop_label(site: Dictionary) -> String:
	return "%s · %s" % [site.name, site.district]


func setup(vehicle_id: String, course: RacingTrack) -> void:
	super.setup(vehicle_id, course)
	_city = course as MetroMap
	order = dispatch.next_order(_city, _player.global_position, -_player.global_basis.z)
	if order == null:
		return
	district = dispatch.sites[order.dropoff_site_id].district
	bay = make_bay_at(Transform3D.IDENTITY, "", BAY_SIZE)
	door = Node3D.new()
	door.name = "DeliveryDoor"
	add_child(door)
	var door_box := BoxMesh.new()
	var door_st := SurfaceTool.new()
	door_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MetroMap.CityEvents._append_colored(door_st, door_box, Transform3D(Basis.from_scale(Vector3(2.25, 2.96, 0.24)), Vector3(0, 1.48, 0)), Color("213842"))
	MetroMap.CityEvents._append_colored(door_st, door_box, Transform3D(Basis.from_scale(Vector3(1.96, 2.74, 0.06)), Vector3(0, 1.47, 0.13)), Color("d37849"))
	MetroMap.CityEvents._append_colored(door_st, door_box, Transform3D(Basis.from_scale(Vector3(1.67, 1.81, 0.04)), Vector3(0, 1.75, 0.17)), Color("234d58"))
	MetroMap.CityEvents._append_colored(door_st, door_box, Transform3D(Basis.from_scale(Vector3(1.65, 0.44, 0.04)), Vector3(0, 2.32, 0.2)), Color("ffd687"))
	MetroMap.CityEvents._append_colored(door_st, door_box, Transform3D(Basis.from_scale(Vector3(0.08, 0.65, 0.13)), Vector3(-0.75, 1.15, 0.25)), LINE_COLOR)
	MetroMap.CityEvents._append_colored(door_st, door_box, Transform3D(Basis.from_scale(Vector3(2.67, 0.18, 1.21)), Vector3(0, 3.04, 0.43)), Color("df5650"))
	MetroMap.CityEvents._commit_prop(door, "DoorMesh", door_st)
	clerk = _person("DeliveryClerk", Color("268b88"))
	customer = _person("WaitingCustomer", Color("e59534"))
	clerk_hand = clerk.get_node("Hand")
	customer_hand = customer.get_node("Hand")
	meal = _player.scooter.create_meal_bag(clerk_hand)
	match order.event:
		&"lantern_festival":
			MetroMap.CityEvents.equip_lantern(customer)
			work_text = "Lantern Festival"
		&"harbor_soup":
			MetroMap.CityEvents.equip_vendor(customer)
			soup_stain = MetroMap.CityEvents.equip_soup(meal)
			work_text = "Harbor Soup"
	_show_pickup()


func _person(title: String, coat: Color) -> Node3D:
	var navy := BAY_PARTS.material(Color("213842"))
	var skin := Color("ba8166")
	var figure := _city.actors.make_pedestrian_figure(self, title, navy, BAY_PARTS.material(coat), BAY_PARTS.material(skin), navy)
	var person: Node3D = figure.node
	figure.right_arm.name = "RightArm"
	var arm: Node3D = figure.left_arm
	arm.rotation.x = -1.38
	var hand := BAY_PARTS.block(person, Vector3(-0.30, 1.04, 0.41), Vector3(0.135, 0.12, 0.14), skin)
	hand.name = "Hand"
	return person


func _place_person(person: Node3D, site: Dictionary) -> void:
	var toward_wall: Vector3 = site.curb.basis.x
	var facing := Basis.looking_at(toward_wall)
	person.global_transform = Transform3D(facing, site.entrance + toward_wall * 0.85 + facing.x * 0.30)


func _show_pickup() -> void:
	var shop := dispatch.sites[order.pickup_site_id]
	_place_person(clerk, shop)
	_place_person(customer, dispatch.sites[order.dropoff_site_id])
	_guide(shop, shop_label(shop))


func _guide(site: Dictionary, label: String, color := LINE_COLOR) -> void:
	_target = site
	bay.show()
	customer.show()
	clerk.visible = order.phase == Phase.TO_SHOP
	door.visible = site.kind in ["residential", "office"]
	door.global_transform = Transform3D(Basis.looking_at(site.curb.basis.x), site.facade - site.curb.basis.x * 0.22)
	bay.global_transform = Transform3D(Basis.looking_at(site.forward), site.bay)
	counter = site.entrance
	set_target(bay, label)
	_city.set_delivery_destination(site, label, color)


func _show_customer() -> void:
	var site := dispatch.sites[order.dropoff_site_id]
	if order.alternate_site_id != &"":
		var side := dispatch.sites[order.alternate_site_id]
		other_bay = make_bay_at(Transform3D(Basis.looking_at(side.forward), side.bay), "", BAY_SIZE)
		_city.guidance.light_entrance(bay, MAIN_LABEL, LINE_COLOR)
		_city.guidance.light_entrance(other_bay, SIDE_LABEL, SIDE_COLOR)
		_preview_entrance(site)
		return
	_place_person(customer, site)
	_guide(site, ("Regatta vendor" if order.event == &"harbor_soup" else "Customer") + " · " + district)


func _preview_entrance(site: Dictionary) -> void:
	var main: bool = site.id == FESTIVAL_MAIN
	_guide(site, MAIN_LABEL if main else SIDE_LABEL, LINE_COLOR if main else SIDE_COLOR)
	_place_person(customer, site)
	detail = SIDE_LABEL if main else MAIN_LABEL


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and other_bay != null:
		var main: bool = _target.id == FESTIVAL_MAIN
		bay.get_node("Entrance/Caption").text = AppLocale.t(MAIN_LABEL if main else SIDE_LABEL)
		other_bay.get_node("Entrance/Caption").text = AppLocale.t(SIDE_LABEL if main else MAIN_LABEL)


func alternate_marker() -> Dictionary:
	var site := dispatch.sites[_alternate_id()]
	return {"pos": site.pos, "kind": "destination", "color": SIDE_COLOR if site.id == FESTIVAL_SIDE else LINE_COLOR}


func can_cycle_stop() -> bool:
	return other_bay != null and not park_lock


func cycle_stop() -> void:
	var next := other_bay
	other_bay = bay
	bay = next
	_preview_entrance(dispatch.sites[_alternate_id()])


func _alternate_id() -> StringName:
	return order.alternate_site_id if _target.id == order.dropoff_site_id else order.dropoff_site_id


func _keep_entrance() -> void:
	order.dropoff_site_id = _target.id
	order.alternate_site_id = &""
	_place_person(customer, _target)
	other_bay.free()
	other_bay = null
	bay.get_node("Entrance").free()


func _select_replacement_customer(start := {}) -> bool:
	var shop := dispatch.sites[order.pickup_site_id]
	for site: Dictionary in dispatch.destinations[district]:
		if not MetroMap.CityScenery.delivery_site_open(_city, site.id):
			continue
		if MetroMap.Roads.delivery_pair_distance(shop, site) < 0.0:
			continue
		if not start.is_empty() and not MetroMap.Roads.delivery_reachable_from(start, site):
			continue
		order.dropoff_site_id = site.id
		return true
	return false


func _refresh_waiting_customer() -> void:
	if order.alternate_site_id != &"" and not MetroMap.CityScenery.delivery_site_open(_city, order.alternate_site_id):
		order.alternate_site_id = &""
	if MetroMap.CityScenery.delivery_site_open(_city, order.dropoff_site_id):
		return
	if order.alternate_site_id != &"":
		order.dropoff_site_id = order.alternate_site_id
		order.alternate_site_id = &""
	elif not _select_replacement_customer():
		customer.hide()
		return
	_place_person(customer, dispatch.sites[order.dropoff_site_id])


func _replace_site() -> void:
	var start := MetroMap.Roads.delivery_start(_player.global_position, -_player.global_basis.z)
	if not start.is_empty() and order.phase == Phase.TO_SHOP:
		var pair := dispatch.find_event_pair(_city, start, order.event)
		if pair.is_empty():
			order.alternate_site_id = &""
			pair = dispatch.find_pair(_city, start, dispatch.destinations[district])
		if not pair.is_empty():
			order.pickup_site_id = pair.shop.id
			order.dropoff_site_id = pair.customer.id
			_show_pickup()
			return
	elif not start.is_empty() and _select_replacement_customer(start):
		_show_customer()
		return
	_clear_site()
	_retry_in = 3.0


func _clear_site() -> void:
	_target = {}
	_city.clear_activity_destination(false)
	bay.hide()
	door.hide()
	clerk.hide()
	customer.hide()
	objective = TITLE
	detail = ""
	action_label = ""


func _parked_for_work(player: ArcadeCar) -> bool:
	if _target.is_empty() or park_lock or completed or _city.repair_navigation_active:
		return false
	if not player.grounded or player.damage >= 1.0 or player.linear_velocity.length() * 3.6 > 0.1 or player._throttle != 0.0:
		return false
	var alternate := other_bay != null and inside_bay(player, other_bay, BAY_SIZE)
	var marker := other_bay if alternate else bay
	var site := dispatch.sites[_alternate_id()] if alternate else _target
	if not inside_bay(player, marker, BAY_SIZE) or absf(player.global_position.y - marker.global_position.y) > 1.0:
		return false
	var start := MetroMap.Roads.delivery_start(player.global_position, -player.global_basis.z)
	if start.is_empty() or start.road.edge.id != site.edge_id or not MetroMap.CityScenery.delivery_site_open(_city, site.id):
		return false
	var relative := marker.global_transform.affine_inverse() * player.global_transform
	if not Rect2(-BAY_SIZE * 0.5, BAY_SIZE).encloses(ArcadeCar.footprint_bounds(player.hull_footprint(), relative)):
		return false
	if order.phase == Phase.TO_SHOP:
		return meal.get_parent() == clerk_hand
	return order.phase == Phase.TO_CUSTOMER and meal.get_parent() == player.scooter.box


func operate(player: ArcadeCar) -> void:
	if not _parked_for_work(player):
		return
	if other_bay != null:
		if inside_bay(player, other_bay, BAY_SIZE):
			cycle_stop()
		_keep_entrance()
	var pickup := order.phase == Phase.TO_SHOP
	order.begin_handoff()
	park_lock = true
	action_label = ""
	detail = "Loading the meal" if pickup else "Handing over the meal"
	_city.actors.set_traffic_focus(player)
	player.scooter.begin_handoff(player.get_parent(), counter, _target.curb, pickup, clerk_hand if pickup else customer_hand, meal)


func advance(delta: float, player: ArcadeCar, _brake: float) -> void:
	if order == null or completed:
		return
	if order.phase in [Phase.TO_SHOP, Phase.COLLECTING] and customer.visible:
		_refresh_waiting_customer()
	if park_lock:
		var pending := meal.get_parent() == clerk_hand if order.phase == Phase.COLLECTING else meal.get_parent() != customer_hand
		if pending and not _target.is_empty() and not MetroMap.CityScenery.delivery_site_open(_city, _target.id):
			_clear_site()
			player.scooter.reverse_handoff()
		player.scooter.advance_handoff(delta)
		if player.scooter.handoff_active:
			return
		_city.actors.set_traffic_focus(null)
		park_lock = false
		assert(player.scooter.rider.get_parent() == player.scooter.body and is_zero_approx(player.scooter.lid.rotation.x))
		var recipient := player.scooter.box if order.phase == Phase.COLLECTING else customer_hand
		var transferred := meal.get_parent() == recipient
		order.remount(transferred)
		if not transferred:
			assert(meal.get_parent() == (clerk_hand if order.phase == Phase.TO_SHOP else player.scooter.box))
		elif order.phase == Phase.COMPLETE:
			completed = true
			bay.hide()
			return
		else:
			_show_customer()
	if _target.is_empty():
		_retry_in -= delta
		if _retry_in > 0.0:
			return
	if other_bay != null:
		if not MetroMap.CityScenery.delivery_site_open(_city, _target.id):
			cycle_stop()
		if not MetroMap.CityScenery.delivery_site_open(_city, _alternate_id()):
			_keep_entrance()
	if _target.is_empty() or not MetroMap.CityScenery.delivery_site_open(_city, _target.id):
		_replace_site()
		if _target.is_empty():
			return
	var pickup := order.phase == Phase.TO_SHOP
	detail = "Park in the pickup bay" if pickup else "Park in the delivery bay"
	if other_bay != null:
		var meeting := dispatch.sites[_alternate_id()] if player.global_position.distance_to(other_bay.global_position) < MEETING_RADIUS else _target
		if customer.global_position.distance_to(meeting.entrance) > MEETING_RADIUS:
			_place_person(customer, meeting)
		detail = SIDE_LABEL if _target.id == FESTIVAL_MAIN else MAIN_LABEL
	action_label = ""
	if _parked_for_work(player):
		action_label = "COLLECT" if pickup else "DELIVER"
		detail = "Meal Pickup" if pickup else TITLE


func end_shift() -> void:
	if park_lock:
		_player.scooter.cancel_handoff()
		_city.actors.set_traffic_focus(null)
	if meal != null:
		meal.free()


func register_impact(impact: float) -> void:
	if soup_stain != null and order.phase == Phase.TO_CUSTOMER and meal.get_parent() == _player.scooter.box and impact > 4.0:
		quality = 1.0
		soup_stain.show()


func describe_quality(value: float) -> String:
	return "Soup spilled" if value > 0.0 else ""
