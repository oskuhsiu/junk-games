extends SceneTree

const MetroCity = preload("res://scripts/metro_city.gd")
const CityLayout = preload("res://scripts/metro_city_layout.gd")
const CityActors = preload("res://scripts/metro_city_actors.gd")
const Building = preload("res://scripts/breakable_building.gd")

var game: RacingGame
var record_path := "res://build/metro-city-smoke-%d.cfg" % OS.get_process_id()
var pictures_dir := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pictures="):
			pictures_dir = arg.trim_prefix("--pictures=")
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	if not pictures_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(pictures_dir)
	var saved := ConfigFile.new()
	saved.save(record_path)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = record_path
	root.add_child(game)
	await _frames(4)
	for scenario: Callable in [
		_verify_picker_and_entry,
		_verify_signals_and_traffic,
		_verify_signal_impact,
		_verify_parked_cars_and_collision,
		_verify_moving_traffic_damage,
		_verify_wreck_sweep,
		_verify_settled_wreck_collision,
		_verify_wreck_lane_blocking,
		_verify_disabled_crash_effects,
		_verify_narrow_alleys,
		_verify_pedestrians_and_dodge,
		_verify_districts_plaza_and_train,
		_verify_props_and_restart,
		_verify_building_impact,
		_verify_aircraft_taxi,
	]:
		if await scenario.call() != true:
			_check(false, "Scenario did not complete: " + scenario.get_method())
			break
	Input.action_release("accelerate")
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Metro City: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_picker_and_entry() -> bool:
	game.hud._free_drive_button.pressed.emit()
	await process_frame
	var picker := game.hud._pages.get("free_drive_select") as Control
	if not _check(picker != null and picker.is_visible_in_tree(), "Free Drive picker opens"):
		return false
	var choices: Array[Button] = []
	for node_name: String in ["PortAlder", "CopperBasin", "PinePass", "SunlitRoom", "MetroCity", "Garage"]:
		var btn := picker.get_node_or_null(NodePath(node_name)) as Button
		if not _check(btn != null and btn.is_visible_in_tree() and not btn.disabled, "Picker exposes %s" % node_name):
			return false
		_check(Rect2(Vector2.ZERO, picker.size).encloses(btn.get_rect()), "%s fits inside picker" % node_name)
		for prev in choices:
			_check(not prev.get_rect().intersects(btn.get_rect()), "%s and %s do not overlap" % [prev.name, btn.name])
		choices.append(btn)
	await _capture("00-free-drive-picker")
	(picker.get_node("MetroCity") as Button).pressed.emit()
	await _frames(35)
	_check(game.free_drive and game.running and game.track is MetroCity, "Metro City starts Free Drive")
	_check(game.track.name == "MetroCity" and game.track.find_child("MetroCityTerrain", false, false) is MeshInstance3D, "Metro City loads terrain mesh")
	_check(game.car.position.distance_to(CityLayout.SPAWN) < 1.5 and game.car.grounded, "Metro City starts at grounded avenue spawn")
	_check(game.hud._lap.text == "MIDTOWN STRIP", "Starts in Midtown Strip district", {"district": game.hud._lap.text})
	_check(game.hud._map.open_area and game.hud._map.street_lines.size() >= 20, "Minimap draws full avenue and alley network", {"lines": game.hud._map.street_lines.size()})
	var building_count := game.track.get_node("CityBuildings").get_child_count()
	_check(building_count >= 90, "City is densely packed with collidable buildings", {"buildings": building_count})
	await _capture("01-midtown-avenue-spawn")
	var start_pos := game.car.position
	await _accelerate(115)
	_check(start_pos.z - game.car.position.z > 14.0 and game.car.grounded, "Drives smoothly north along Midtown boulevard", {"pos": str(game.car.position)})
	return true


func _verify_signals_and_traffic() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	_check(actors.signal_root.get_child_count() == 64, "All 16 intersections have 4 traffic signal posts", {"posts": actors.signal_root.get_child_count()})
	_check(actors.traffic_cars.size() >= 24, "Active AI traffic fleet populates avenues", {"traffic": actors.traffic_cars.size()})
	var seen_states := {}
	var initial_positions: Array[Vector3] = []
	for c in actors.traffic_cars:
		initial_positions.append(c.pos)
	await _place_at(Vector3(62.4, 0.76, 86.0), 0.0)
	await _capture("02-intersection-traffic-lights")
	for step in range(13):
		seen_states[actors.signal_state(2, 2, "z")] = true
		actors.step_city(1.0, game.car.global_position)
	_check(seen_states.has(CityActors.SignalColor.GREEN) and seen_states.has(CityActors.SignalColor.AMBER) and seen_states.has(CityActors.SignalColor.RED), "Traffic lights cycle cleanly through Green, Amber, and Red", {"states": seen_states.keys()})
	var moved_count := 0
	for i in range(actors.traffic_cars.size()):
		if actors.traffic_cars[i].pos.distance_to(initial_positions[i]) > 3.0:
			moved_count += 1
	_check(moved_count >= 16, "AI traffic vehicles actively drive along city avenues", {"moved": moved_count})
	var stopped_for_red := false
	actors.elapsed = 12.0
	for _frame in range(180):
		actors.step_city(1.0 / 60.0, Vector3(999.0, 0.0, 999.0))
		for c in actors.traffic_cars:
			if c.speed < 0.35 and c.braking:
				stopped_for_red = true
				break
		if stopped_for_red:
			break
	_check(stopped_for_red, "AI traffic brakes and stops cleanly for red lights")
	actors.reset_actors()
	var probe: Dictionary = actors.traffic_cars[1]
	var ahead: Vector3 = probe.pos + probe.forward * (probe.half_len + 2.0)
	actors.step_city(1.0 / 60.0, ahead + Vector3.UP * 88.0)
	_check(probe.hold == 0.0, "AI traffic ignores an aircraft overhead")
	actors.reset_actors()
	actors.step_city(1.0 / 60.0, ahead + Vector3.UP * 0.76)
	_check(probe.hold >= 0.8, "AI traffic yields to the same approach at street level")
	return true


func _verify_signal_impact() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	game.restart_run()
	await _frames(10)
	var post := actors.signal_root.get_node("Signal_2_2_0") as CityActors.BreakableSignalPost
	var neighbor := actors.signal_root.get_node("Signal_1_1_0") as CityActors.BreakableSignalPost
	var live_materials: Array[Material] = []
	for lens in post.lenses:
		live_materials.append(lens.material_override)
	_check(get_nodes_in_group(&"metro_city_signals").size() == 64 and live_materials.size() == 5, "All signal posts can break and have five controllable lenses")
	var start := post.global_position
	_check(post.apply_crash_impact(6999.0, Vector3.RIGHT, start + Vector3.UP) == &"sign_hit" and not post.broken, "A subthreshold nudge leaves the signal upright")
	await _place_at(start + Vector3(-18.0, 0.67, 0.0), -PI * 0.5)
	var strike := await _accelerate_into(post, 170)
	_check(strike >= 7000.0 and post.broken, "Rally Pickup snaps a Metro City traffic signal", {"strength": strike})
	_check(_has_fixed_impact_damage(strike), "Signal impact deals full fixed-obstacle car damage", {"damage": game.car.damage})
	var dark_lenses := true
	var neighbor_powered := false
	for i in live_materials.size():
		var failed_lens := post.lenses[i].material_override as StandardMaterial3D
		var live_lens := neighbor.lenses[i].material_override as StandardMaterial3D
		dark_lenses = dark_lenses and failed_lens != live_lens and not failed_lens.emission_enabled and failed_lens.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		neighbor_powered = neighbor_powered or live_lens.emission_enabled
		_check(live_lens == live_materials[i], "Neighbor signal retains shared lens %d" % i)
	_check(dark_lenses and neighbor_powered, "Only the broken signal loses power")
	var paused_pose := post.visual.transform
	game.toggle_pause()
	await _frames(15)
	_check(post.visual.transform.is_equal_approx(paused_pose), "Signal toppling freezes while paused")
	game.start_run()
	await _frames(30)
	var landed_pose := post.visual.transform
	await _frames(18)
	_check(post.visual.transform.is_equal_approx(landed_pose) and post.visual.position.y <= 0.17, "Signal fall ends within half a second and the pole rests flush")
	var hit := _ray(start + Vector3.UP * 2.0 + Vector3.LEFT, start + Vector3.UP * 2.0 + Vector3.RIGHT)
	_check(post.visual.basis.y.dot(Vector3.RIGHT) > 0.8 and post.stump.visible and hit.get("collider") != post and post.colliders.all(func(h: CollisionShape3D) -> bool: return h.disabled), "Sheared signal leans along the impact and frees the passage")
	game.restart_run()
	await _frames(12)
	hit = _ray(start + Vector3.UP * 2.0 + Vector3.LEFT, start + Vector3.UP * 2.0 + Vector3.RIGHT)
	_check(not post.broken and not post.stump.visible and post.visual.transform.is_equal_approx(Transform3D.IDENTITY) and hit.get("collider") == post, "Restart restores the upright signal and real collision")
	var power_restored := false
	for i in live_materials.size():
		var lens := post.lenses[i].material_override as StandardMaterial3D
		power_restored = power_restored or lens.emission_enabled
		_check(lens == live_materials[i], "Restart restores signal lens %d to its live material" % i)
	_check(power_restored, "Restart powers the signal again")
	return true


func _verify_parked_cars_and_collision() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	_check(actors.parked_bodies.size() >= 45, "Roadside parked cars line city curbs", {"parked": actors.parked_bodies.size()})
	var clear_of_alleys := true
	for body in actors.parked_bodies:
		var p := Vector2(body.position.x, body.position.z)
		for mid in CityLayout.BLOCK_MIDS:
			if absf(p.x - mid) < 4.5 or absf(p.y - mid) < 4.5:
				clear_of_alleys = false
				break
	_check(clear_of_alleys, "No parked car obstructs an alley entrance")
	var sample_parked := actors.parked_bodies[0]
	for body in actors.parked_bodies:
		if absf(body.position.x - 69.3) < 1.5 and body.position.z > 80.0 and body.position.z < 160.0:
			sample_parked = body
			break
	var approach := sample_parked.position + Vector3(0.0, 0.76, 16.0)
	await _place_at(approach, 0.0)
	await _capture("03-roadside-parking-and-traffic")
	var before_damage := game.car.damage
	var parking_pose := sample_parked.global_transform
	var paint := sample_parked.damage.paint
	var paint_color := paint.albedo_color
	var twin: CityActors.ParkedCar
	for candidate in actors.parked_bodies:
		if candidate != sample_parked and candidate.damage.paint == paint:
			twin = candidate
			break
	var strike := await _accelerate_into(sample_parked, 160)
	_check(game.car.damage > before_damage, "Parked roadside cars have solid collision that damages player on impact", {"damage": game.car.damage})
	_check(_has_fixed_impact_damage(strike), "Parked car still deals full fixed-obstacle damage")
	var damage := sample_parked.damage
	await _frames(16)
	_check(damage.wrecked and damage.smoke != null and damage.smoke.emitting and damage.collider.disabled, "Parked car impact leaves a smoking wreck with a clear collision path", {"strength": strike})
	_check(sample_parked.global_position.y > 0.2 and sample_parked.global_position.distance_to(parking_pose.origin) > 0.5 and damage.basis.y.dot(Vector3.UP) < 0.98, "Parked wreck hops and tumbles away from the collision")
	_check(twin != null and not twin.damage.wrecked and twin.damage.paint_meshes[0].material_override == paint and paint.albedo_color == paint_color and damage.paint_meshes[0].material_override != paint, "Parked wreck gets its own charred paint and leaves a matching car intact")
	game.restart_run()
	await _frames(12)
	_check(not damage.wrecked and not damage.smoke.emitting and not damage.collider.disabled and sample_parked.global_transform.is_equal_approx(parking_pose) and damage.paint_meshes[0].material_override == paint, "Restart restores parked car pose, material, smoke and collision")
	return true


func _verify_moving_traffic_damage() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	var entry: Dictionary = actors.traffic_cars[1]
	var traffic: CityActors.TrafficCar = entry.body
	var damage := traffic.damage
	var paint := damage.paint
	var paint_color := paint.albedo_color
	var visible_lights := damage.light_materials.duplicate()
	var oncoming: Vector3 = entry.forward
	var moving_start := traffic.global_position
	await _place_at(moving_start + oncoming * 28.0 + Vector3.UP * 0.76, atan2(oncoming.x, oncoming.z))
	_check(traffic.global_position.distance_to(moving_start) > 0.5 and entry.speed > 0.5, "Approaching AI car is moving before the crash")
	var strike := await _accelerate_into(traffic, 210)
	var wreck_start := traffic.global_position
	var stopped_dist: float = entry.dist
	_check(strike >= damage.wreck_strength and damage.wrecked and entry.speed == 0.0, "Head-on crash wrecks moving traffic and stops its AI", {"strength": strike})
	_check(_has_fixed_impact_damage(strike), "Moving AI car still deals full fixed-obstacle damage", {"damage": game.car.damage})
	await _frames(14)
	var private_material := damage.paint_meshes[0].material_override as StandardMaterial3D
	var lights_off := not damage.brake_lights.visible and damage.lights.all(func(light: MeshInstance3D) -> bool: return not (light.material_override as StandardMaterial3D).emission_enabled)
	_check(damage.smoke != null and damage.smoke.emitting and damage.collider.disabled and lights_off and private_material != paint and paint.albedo_color == paint_color, "Traffic wreck has dark paint and smoke, power off and disabled collision")
	_check(traffic.global_position.distance_to(wreck_start) > 0.5 and traffic.global_position.y > 0.2 and damage.basis.y.dot(Vector3.UP) < 0.98 and is_equal_approx(entry.dist, stopped_dist), "Traffic wreck tumbles freely without advancing along the AI loop")
	var paused_pose := traffic.global_transform
	var paused_tilt := damage.transform
	game.toggle_pause()
	await _frames(16)
	_check(traffic.global_transform.is_equal_approx(paused_pose) and damage.transform.is_equal_approx(paused_tilt), "Traffic wreck pauses mid-tumble")
	game.start_run()
	await _frames(170)
	var settled := traffic.global_position
	await _frames(20)
	var lowest_vertex := INF
	for part: MeshInstance3D in damage.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree():
			for vertex in part.mesh.get_faces():
				lowest_vertex = minf(lowest_vertex, part.to_global(vertex).y)
	_check(settled.distance_to(traffic.global_position) < 0.02 and absf(lowest_vertex) < 0.08 and damage.basis.y.dot(Vector3.UP) < 0.997 and is_equal_approx(entry.dist, stopped_dist), "Traffic wreck lands, slides to a stop and rests crookedly at street level", {"lowest_vertex": lowest_vertex})
	game.restart_run()
	_check(traffic.transform.is_equal_approx(damage.start_transform) and is_equal_approx(entry.dist, entry.start_dist), "Restart returns wrecked traffic to its original loop position")
	await _frames(20)
	var restored_lights := true
	for i in visible_lights.size():
		restored_lights = restored_lights and damage.lights[i].material_override == visible_lights[i]
	_check(not damage.wrecked and not damage.smoke.emitting and not damage.collider.disabled and damage.paint_meshes[0].material_override == paint and restored_lights and is_zero_approx(damage.wheels[0].rotation.y), "Restart restores traffic paint, headlights, wheels, smoke and collision")
	_check(entry.speed > 0.0 and absf(entry.dist - entry.start_dist) > 0.5, "Restored traffic resumes its AI loop")
	var toward := -traffic.global_basis.z
	var light_hit := traffic.apply_crash_impact(4499.0, toward, traffic.global_position + Vector3.UP)
	_check(light_hit == &"drum_hit" and damage.damage_ratio == 0.0 and not damage.smoke.emitting, "A gentle traffic hit leaves its bodywork intact")
	var dent := traffic.apply_crash_impact(4500.0, toward, traffic.global_position + Vector3.UP)
	_check(dent == &"drum_hit" and not damage.wrecked and damage.smoke.emitting and damage.chassis.scale.y < 1.0 and entry.hold >= 1.4 and damage.paint_meshes[0].material_override == paint, "Medium road impact dents, smokes and briefly holds traffic")
	var bus: CityActors.TrafficCar = actors.traffic_cars[0].body
	var bus_hit := bus.global_position + Vector3.UP
	_check(bus.damage.wreck_strength == 28000.0 and bus.apply_cannon_hit(Vector3.RIGHT, bus_hit) == &"drum_hit" and not bus.damage.wrecked, "First cannon round dents the heavier bus")
	_check(bus.apply_cannon_hit(Vector3.RIGHT, bus_hit) == &"drum_hit" and not bus.damage.wrecked, "Bus remains driveable after its second cannon round")
	_check(bus.apply_cannon_hit(Vector3.RIGHT, bus_hit) == &"drum_break" and bus.damage.wrecked, "Third cannon round wrecks the bus")
	game.restart_run()
	await _frames(10)
	_check(not bus.damage.wrecked and not bus.damage.smoke.emitting and not bus.damage.collider.disabled and damage.damage_ratio == 0.0 and entry.hold == 0.0, "Restart clears bus wreck and cumulative traffic damage")
	return true


func _verify_wreck_sweep() -> bool:
	var city := game.track as MetroCity
	var wall: Dictionary
	var wreck: CityActors.ParkedCar
	var push := Vector3.ZERO
	for body in city.actors.parked_bodies:
		var height := body.global_position + Vector3.UP
		for direction: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var hit := _ray(height + direction * 3.0, height + direction * 8.0)
			if hit.get("collider") is Building and (hit.normal as Vector3).dot(-direction) > 0.99:
				wall = hit
				wreck = body
				push = direction
				break
		if wreck != null:
			break
	if not _check(wreck != null, "A parked car has a clear run to a nearby storefront"):
		return false
	var wall_normal: Vector3 = wall.normal
	var wall_offset := wall_normal.dot(wall.position)
	var start := wreck.global_position
	var closest := INF
	var approach := 0.0
	var bounced := false
	wreck.apply_crash_impact(wreck.damage.wreck_strength * 2.4, push, start + Vector3.UP)
	for frame in 155:
		await physics_frame
		var chassis: AABB = wreck.damage.chassis.global_transform * wreck.damage.chassis_bounds
		closest = minf(closest, wall_normal.dot(chassis.get_support(-wall_normal)) - wall_offset)
		approach = maxf(approach, (wreck.global_position - start).dot(push))
		bounced = bounced or wreck.damage._velocity.dot(push) < -0.2
	_check(approach > 0.6 and closest >= -0.05 and bounced, "A wreck reaches the storefront and rebounds without its chassis clipping inside", {"approach": approach, "clearance": closest, "bounced": bounced})
	game.restart_run()
	await _frames(4)
	wreck.global_position = Vector3(60.0, 3.0, CityLayout.BARRIER_LIMIT - 5.0)
	var limit := CityLayout.BARRIER_LIMIT - Vector2(wreck.damage.hull.x, wreck.damage.hull.z).length() * 0.5
	wreck.apply_crash_impact(wreck.damage.wreck_strength * 2.4, Vector3.BACK, wreck.global_position + Vector3.UP)
	var furthest := -INF
	for frame in 120:
		await physics_frame
		furthest = maxf(furthest, wreck.global_position.z)
	_check(furthest > CityLayout.BARRIER_LIMIT - 4.9 and furthest <= limit + 0.01 and absf(wreck.global_position.x) <= limit, "Even a wreck launched above a barrier stays within the hull-adjusted map bounds", {"furthest": furthest, "limit": limit})
	game.restart_run()
	return true


func _verify_settled_wreck_collision() -> bool:
	var city := game.track as MetroCity
	var wreck := city.actors.parked_bodies[0]
	await _place_at(Vector3(60.0, 0.76, 113.0), 0.0)
	wreck.global_transform = Transform3D(Basis.IDENTITY, Vector3(60.0, 0.0, 113.0))
	var damage := wreck.damage
	wreck.apply_crash_impact(damage.wreck_strength, Vector3.RIGHT, wreck.global_position + Vector3.UP)
	damage._velocity = Vector3.ZERO
	damage._spin = Vector3.ZERO
	await _frames(90)
	_check(damage._settled and damage.collider.disabled, "A settled wreck keeps the hull disabled while the player overlaps it")
	await _place_at(Vector3(60.0, 0.76, 100.0), 0.0)
	var shape := damage.collider.shape as BoxShape3D
	var right := damage.chassis.global_basis.x.normalized() * 3.0
	var center := damage.collider.global_position
	_check(not damage.collider.disabled and _ray(center + right, center - right).get("collider") == wreck, "The settled wreck has a solid hull once the player clears it")
	_check(shape.size.y < damage.hull.y and damage.collider.global_basis.y.is_equal_approx(damage.chassis.global_basis.y.normalized()), "The wreck hull follows the crushed chassis height and tilt")
	game.restart_run()
	await _frames(4)
	_check(not damage.collider.disabled and (damage.collider.shape as BoxShape3D).size.is_equal_approx(damage.hull) and damage.collider.basis.is_equal_approx(Basis.IDENTITY), "Restart restores the original vehicle collider shape and orientation")
	return true


func _verify_wreck_lane_blocking() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	await _place_at(Vector3(-61.0, 0.76, 100.0), 0.0)
	var fleet := actors.traffic_cars
	var driver: Dictionary = fleet[1].duplicate()
	driver.pts = PackedVector2Array([Vector2(60.0, 155.0), Vector2(60.0, 95.0), Vector2(64.0, 95.0), Vector2(64.0, 155.0)])
	driver.segs = PackedFloat32Array([60.0, 4.0, 60.0, 4.0])
	driver.total = 128.0
	for obstacle: PhysicsBody3D in [actors.parked_bodies[0], fleet[0].body]:
		var damage: CityActors.VehicleDamage = obstacle.damage
		var lane_traffic: Array[Dictionary] = [driver]
		if obstacle == fleet[0].body:
			lane_traffic.append(fleet[0])
		actors.traffic_cars = lane_traffic
		driver.dist = 0.0
		driver.speed = driver.cruise_speed
		driver.hold = 0.0
		actors._place_traffic_car(driver, 0.0)
		obstacle.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(60.0, 0.0, 140.0))
		obstacle.apply_crash_impact(damage.wreck_strength, Vector3.FORWARD, obstacle.global_position + Vector3.UP)
		damage._velocity = Vector3.ZERO
		damage._spin = Vector3.ZERO
		await _frames(185)
		_check(driver.braking and is_zero_approx(driver.speed) and driver.pos.z > 144.0, "Intact traffic stops behind a lane-blocking %s" % obstacle.name, {"speed": driver.speed, "position": driver.pos})
		obstacle.position.x = 72.0
		await _frames(200)
		_check(driver.pos.z < 138.0 and driver.speed > 1.0, "Traffic passes %s when the wreck clears the lane" % obstacle.name, {"speed": driver.speed, "position": driver.pos})
		damage.reset()
	actors.traffic_cars = fleet
	game.restart_run()
	return true


func _verify_disabled_crash_effects() -> bool:
	var city := game.track as MetroCity
	var car := city.actors.parked_bodies.back() as CityActors.ParkedCar
	var intensity := city.crash_effect_intensity
	city.crash_effect_intensity = 0.0
	car.apply_crash_impact(car.damage.wreck_strength, Vector3.FORWARD, car.global_position + Vector3.UP)
	await _frames(4)
	_check(car.damage.wrecked and car.damage.smoke == null, "Effects at zero produce a wreck without creating smoke")
	game.restart_run()
	await _frames(4)
	_check(not car.damage.wrecked and car.damage.smoke == null and not car.damage.collider.disabled, "Restart restores a wreck with effects disabled and no smoke node")
	city.crash_effect_intensity = 1.0
	car.apply_crash_impact(car.damage.wreck_strength, Vector3.FORWARD, car.global_position + Vector3.UP)
	await _frames(2)
	var existing_smoke := car.damage.smoke
	_check(existing_smoke != null and existing_smoke.emitting, "A wreck produces smoke when crash effects are enabled")
	city.crash_effect_intensity = 0.0
	await _frames(2)
	_check(existing_smoke != null and not existing_smoke.emitting and not existing_smoke.visible, "Turning off crash effects stops smoke from an existing wreck")
	city.crash_effect_intensity = intensity
	game.restart_run()
	return true


func _verify_narrow_alleys() -> bool:
	await _place_at(Vector3(-121.25, 0.76, 166.0), 0.0)
	_check(game.hud._lap.text == "OLD TOWN ALLEYS", "Old Town alley shows Old Town Alleys district", {"district": game.hud._lap.text})
	await _capture("04-old-town-alley")
	var start_z := game.car.position.z
	await _accelerate(220)
	_check(start_z - game.car.position.z > 30.0 and absf(game.car.position.x + 121.25) < 3.6 and game.car.grounded, "Drives cleanly through narrow Old Town cobblestone alley", {"pos": str(game.car.position)})
	await _place_at(Vector3(0.0, 0.76, 18.0), 0.0)
	await _capture("05-financial-alley-skybridge")
	var sky_start_z := game.car.position.z
	await _accelerate(210)
	_check(sky_start_z - game.car.position.z > 28.0 and game.car.grounded, "Drives cleanly under Financial Core skybridge alley", {"pos": str(game.car.position)})
	return true


func _verify_pedestrians_and_dodge() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	_check(actors.pedestrians.size() >= 48, "Sidewalks and crosswalks are populated with pedestrians", {"pedestrians": actors.pedestrians.size()})
	var target_ped: Dictionary = actors.pedestrians[0]
	for ped in actors.pedestrians:
		if ped.kind == "crosswalk" and ped.ix == 2 and ped.iz == 2:
			target_ped = ped
			break
	actors.elapsed = 1.0 if target_ped.walk_axis == "z" else 12.0
	var start_p: Vector3 = target_ped.node.position
	for _i in range(90):
		actors.step_city(1.0 / 60.0, Vector3(999.0, 0.0, 999.0))
	var walked_dist: float = target_ped.node.position.distance_to(start_p)
	_check(walked_dist > 1.5, "Crosswalk pedestrian advances across zebra crossing on green", {"walked_m": walked_dist})
	var ped_pos: Vector3 = target_ped.node.position
	await _place_at(Vector3(ped_pos.x, 0.76, ped_pos.z + 9.0), 0.0)
	await _capture("06-crosswalk-pedestrians")
	for _i in range(30):
		actors.step_city(1.0 / 60.0, ped_pos + Vector3(0.0, 0.0, 1.5))
	_check((target_ped.dodge as Vector2).length() > 0.4, "Pedestrian sidesteps away when player car gets close", {"dodge": (target_ped.dodge as Vector2).length()})
	game.restart_run()
	var a: Vector2 = target_ped.a
	var b: Vector2 = target_ped.b
	var midpoint := a.lerp(b, 0.5)
	target_ped.dist = target_ped.total * 0.5
	var center := Vector3(midpoint.x, 0.0, midpoint.y)
	actors.step_city(1.0 / 60.0, center + Vector3.UP * 48.0)
	_check((target_ped.dodge as Vector2).is_zero_approx() and target_ped.hop == 0.0, "A pedestrian underneath an aircraft keeps walking without dodging")
	var road := (b - a).normalized().orthogonal()
	var forward := Vector3(road.x, 0.0, road.y)
	await _place_at(center - forward * 7.0 + Vector3.UP * 0.76, atan2(-forward.x, -forward.z))
	var dodge := 0.0
	var hop_height := 0.0
	Input.action_press("accelerate")
	for _i in range(100):
		await physics_frame
		dodge = maxf(dodge, (target_ped.dodge as Vector2).length())
		hop_height = maxf(hop_height, target_ped.node.position.y)
	Input.action_release("accelerate")
	_check(dodge > 0.4 and hop_height > 0.34 and (game.car.global_position - center).dot(forward) > 1.0 and game.car.damage == 0.0, "Ground approach makes the pedestrian hop and dodge while the car crosses without damage", {"dodge": dodge, "height": hop_height, "damage": game.car.damage})
	return true


func _verify_districts_plaza_and_train() -> bool:
	var city := game.track as MetroCity
	var checks_list := [
		[Vector3(-24.0, 0.76, 33.0), -0.35, "FINANCIAL CORE"],
		[Vector3(-96.0, 0.76, -68.0), 0.0, "UPTOWN PARK"],
		[Vector3(0.0, 0.76, -180.0), 0.0, "TRANSIT QUARTER"],
	]
	for item in checks_list:
		await _place_at(item[0], item[1])
		_check(game.hud._lap.text == item[2], "District updates to %s" % item[2], {"got": game.hud._lap.text})
	await _place_at(Vector3(-24.0, 0.76, 34.0), -0.22)
	await _frames(6)
	_check(city.near_plaza_lookout(game.car.global_position), "Detects proximity to Metro Plaza lookout")
	_check(game.hud._work_button.visible and game.hud._work_button.text.contains("PANORAMA"), "Shows PANORAMA action at Metro Plaza", {"button": game.hud._work_button.text})
	await _capture("07-metro-plaza-lookout")
	game.hud.work_requested.emit()
	await _frames(4)
	_check(game.hud._overlay_kind == "photo" and not game.running, "PANORAMA action opens Photo Mode")
	game.hud.close_orbit()
	await process_frame
	game.start_run()
	await _frames(4)
	var train_x0 := city.actors.train_root.position.x
	for _i in range(120):
		city.actors.step_city(1.0 / 60.0, Vector3(999.0, 0.0, 999.0))
	_check(absf(city.actors.train_root.position.x - train_x0) > 10.0, "Elevated metro train glides across northern viaduct")
	city.actors._train_x = 8.0
	city.actors.train_root.position.x = 8.0
	await _place_at(Vector3(24.0, 0.76, -174.0), 0.35)
	await _capture("08-transit-viaduct-train")
	await _capture_overview()
	return true


func _verify_props_and_restart() -> bool:
	var city := game.track as MetroCity
	var cone := city.road_props[0]
	var prop_start := city._prop_starts[0].origin
	await _place_at(Vector3(prop_start.x, 0.76, prop_start.z + 18.0), 0.0)
	await _accelerate(160)
	_check(cone.broken and cone.global_position.distance_to(prop_start) > 0.4, "Roadwork cone breaks and scatters on impact")
	if game.running:
		game.toggle_pause()
		await process_frame
	game.hud.restart_requested.emit()
	await _frames(40)
	_check(game.running and game.car.position.distance_to(CityLayout.SPAWN) < 1.5, "Restart returns car to Midtown spawn")
	_check(not cone.broken and cone.global_position.distance_to(prop_start) < 0.4, "Restart restores broken roadwork cone")
	_check(game.car.damage == 0.0 and city.actors.elapsed < 1.5, "Restart clears damage and resets signal timer")
	return true


func _verify_building_impact() -> bool:
	await _select_vehicle("concrete_mixer")
	var building := game.track.get_node("CityBuildings/CityBuilding_069") as Building
	if not _check(building != null and building.is_in_group(&"breakable_buildings"), "Metro City streetscape uses breakable structures"):
		return false
	await _place_at(Vector3(257.0, 0.78, -143.5), PI * 0.5)
	var outside := Vector3(248.0, 1.75, -143.5)
	var inside := Vector3(240.0, 1.75, -143.5)
	_check(_ray(outside, inside).get("collider") == building, "Intact Metro City building has solid exterior collision")
	game.car.linear_velocity = Vector3.LEFT * 22.0
	var strike := await _accelerate_into(building, 60)
	await _frames(2)
	var ruin: MeshInstance3D
	if building.damage_art != null:
		ruin = building.damage_art.get_node_or_null("FallenStructure") as MeshInstance3D
	_check(strike >= Building.COLLAPSE[building.kind] and building.damage_stage == 3 and ruin != null and ruin.mesh != null and game.car.damage > 0.0, "Heavy road vehicle collapses a Metro City building into visible ruins", {"strength": strike})
	_check(_ray(outside, inside).get("collider") != building, "Building collapse clears the struck passage")
	game.restart_run()
	await _frames(12)
	_check(building.damage_stage == 0 and building.damage_art == null and _ray(outside, inside).get("collider") == building, "Restart restores the intact Metro City building and collision")
	return true


func _verify_aircraft_taxi() -> bool:
	await _select_vehicle("airfield_plane", "10-metro-garage-ticket")
	var before := game.car.global_position
	_check(game.car.is_aircraft and game.car.grounded and before.distance_to(CityLayout.AIRFIELD_SPAWN) < 1.5, "Aircraft spawns grounded on wide western boulevard", {"pos": str(before)})
	await _accelerate(150)
	_check(before.z - game.car.global_position.z > 14.0 and game.car.grounded, "Aircraft taxis cleanly along boulevard", {"dist": before.z - game.car.global_position.z})
	return true


func _select_vehicle(id: String, garage_capture := "") -> void:
	if game.running:
		game.toggle_pause()
		await process_frame
	game.hud.selection_requested.emit()
	await process_frame
	if not garage_capture.is_empty():
		await _capture(garage_capture)
	var target := RacingGame.VEHICLE_IDS.find(id)
	while game.vehicle_index != target:
		game.hud.vehicle_requested.emit()
		await process_frame
	game.hud._drive_button.pressed.emit()
	await _frames(35)


func _capture_overview() -> void:
	if pictures_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var saved_cam := game.camera.global_transform
	var saved_fov := game.camera.fov
	game.set_process(false)
	game.camera.fov = 56.0
	game.camera.global_position = Vector3(145.0, 128.0, 175.0)
	game.camera.look_at(Vector3(-12.0, 18.0, -18.0), Vector3.UP)
	await _capture("09-metro-skyline-overview")
	game.camera.global_transform = saved_cam
	game.camera.fov = saved_fov
	game.set_process(true)


func _place_at(pos: Vector3, yaw: float) -> void:
	if not game.running and game._started:
		game.start_run()
	await physics_frame
	game.car.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.sleeping = false
	game.car.reset_physics_interpolation()
	game._camera_initialized = false
	await _frames(18)


func _accelerate(count: int) -> void:
	if not game.running and game._started:
		game.start_run()
	Input.action_press("accelerate")
	for _i in count:
		if not game.running and game._started:
			game.start_run()
		await physics_frame
	Input.action_release("accelerate")


func _accelerate_into(target: PhysicsBody3D, frame_limit: int) -> float:
	var strengths: Array[float] = []
	var collect := func(body: PhysicsBody3D, strength: float, _normal: Vector3) -> void:
		if body == target:
			strengths.append(strength)
	game.car.free_drive_impact.connect(collect)
	Input.action_press("accelerate")
	for _i in frame_limit:
		await physics_frame
		if not strengths.is_empty():
			break
	Input.action_release("accelerate")
	game.car.free_drive_impact.disconnect(collect)
	return strengths[0] if not strengths.is_empty() else 0.0


func _has_fixed_impact_damage(strength: float) -> bool:
	var safe_speed := 4.0 + game.car.mass * 0.0009
	var expected := clampf((strength / game.car.mass - safe_speed) / ArcadeCar.CRUSH_SPEED_RANGE, 0.0, 1.0)
	return expected > 0.0 and is_equal_approx(game.car.damage, expected)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [game.car.get_rid()])
	return game.get_world_3d().direct_space_state.intersect_ray(query)


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _capture(key: String) -> void:
	if pictures_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(pictures_dir.path_join(key + ".png")) == OK, "Saved capture " + key)


func _check(condition: bool, label: String, details: Dictionary = {}) -> bool:
	checks += 1
	if condition:
		print("PASS ", label, " ", details)
	else:
		failures += 1
		push_error("FAIL %s %s" % [label, details])
	return condition
