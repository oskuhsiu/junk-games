extends SceneTree

const Layout = preload("res://scripts/port_alder_layout.gd")
const SITES := {
	"PortAlder": [Vector2(-44, -153), &"orchard"],
	"CopperBasin": [Vector2(-226, 110), &"saguaro"],
	"PinePass": [Vector2(-74, 130), &"spruce"],
}

var game: RacingGame
var checks := 0
var failures := 0
var watched: StaticBody3D
var hit := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = OS.get_temp_dir().path_join("scenery-smoke-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	await _frames(2)
	for destination: String in SITES:
		if await _destination(destination) != true:
			_check(false, destination + " scenario did not complete")
	Input.action_release("accelerate")
	var record := game.record_path
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	if FileAccess.file_exists(record):
		DirAccess.remove_absolute(record)
	print("Scenery destruction: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _destination(destination: String) -> bool:
	var town := destination == "PortAlder"
	if town:
		await _enter(destination, "family_sedan")
		var home := _house_at(SITES[destination][0])
		if not _check(home != null, "Ordinary Port Alder home is breakable"):
			return false
		var buildings := get_nodes_in_group(&"port_alder_buildings")
		_check(buildings.size() == Layout.lots().size() + 1 and buildings.all(func(body: Node) -> bool: return body.is_in_group(&"breakable_buildings")), "All %d lots and the airfield hangar have breakable bodies" % Layout.lots().size())
		var orchard := _accessible_tree(get_nodes_in_group(&"free_drive_trees"))
		if not _check(orchard != null, "An orchard trunk is present for the sedan"):
			return false
		await _impact(orchard, Vector3.FORWARD, 6.0, 5.2)
		_check(orchard.get("stage") == 0, "Sedan's slow impact leaves the orchard tree standing")
		await _impact(home, Vector3.FORWARD, 3.0, 10.0)
		_check(home.get("damage_stage") == 0, "Gentle sedan contact leaves the house intact")
		await _impact(home, Vector3.FORWARD, 18.0, 10.0, 1.3)
		_check(home.get("damage_stage") == 1, "Sedan dents the wall at 18 m/s")
		var crack := home.find_child("Cracked", false, false)
		if _check(crack != null and crack.get_child_count() > 0, "Cracked home has a visible surface mark") and not hit.is_empty():
			var scar := crack.get_child(0) as MeshInstance3D
			var bounds := scar.global_transform * scar.get_aabb()
			_check(bounds.grow(0.35).has_point(hit.point), "The crack overlaps the actual sedan contact point")
		await _impact(home, Vector3.BACK, 30.0, 10.0, 0.8)
		_check(home.get("damage_stage") == 2, "Stronger sedan impact leaves a partial ruin")
		var mid := home.global_position + Vector3.UP * 2.0
		var front := _ray(mid + Vector3.FORWARD * 7.0, mid + Vector3.BACK * 7.0)
		var back := _ray(mid + Vector3.BACK * 7.0, mid)
		_check(front.get("collider") == home and front.position.z > mid.z - 3.0 and back.get("collider") == home and back.position.z > mid.z + 4.0, "The struck side caves in while the opposite wall remains solid")
	await _enter(destination, "concrete_mixer")
	var building := _house_at(SITES[destination][0])
	var trees := get_nodes_in_group(&"free_drive_trees")
	if not _check(building != null and trees.size() > 1, destination + " exposes its building and independent trees"):
		return false
	_check(trees.all(func(tree: Node) -> bool: return tree.get("species") == SITES[destination][1]), "%s has %d %s" % [destination, trees.size(), SITES[destination][1]])
	if not town:
		var names := ["QuarryScaleHouse", "CopperHeadframe", "OreHoppers"] if destination == "CopperBasin" else ["RangerLodge", "SummitLookout"]
		for label: String in names:
			_check(game.track.get_node(label).is_in_group(&"breakable_buildings"), label + " is a breakable landmark")
	if town:
		_check(trees.size() == Layout.orchard_trees().size(), "Every orchard planting has an independent collision target")
	var direction := Vector3.BACK if destination == "PinePass" else Vector3.FORWARD
	var center := building.global_position
	await _impact(building, direction, 18.0, 12.0)
	_check(building.get("damage_stage") == 3, destination + " mixer collapses the building at 18 m/s")
	Input.action_press("accelerate")
	for tick in 260:
		await physics_frame
		if (game.car.global_position - center).dot(direction) > 6.5:
			break
	Input.action_release("accelerate")
	_check((game.car.global_position - center).dot(direction) > 6.5, destination + " mixer drives past the far wall")
	var passage := center + Vector3.UP * 1.6
	_check(_ray(passage - direction * 7.0, passage + direction * 7.0).is_empty(), destination + " former walls leave a clear central passage")
	var tree := _accessible_tree(trees)
	if not _check(tree != null, destination + " has an accessible standing trunk"):
		return false
	if await _tree_test(tree, direction) != true:
		return false
	if town and await _orchard_drive() != true:
		return false
	_check(building.get("damage_stage") == 3 and tree.get("stage") == 2, destination + " keeps both wrecks during the same drive")
	game.hud.restart_requested.emit()
	await _frames(8)
	_check(building.get("damage_stage") == 0 and trees.all(func(t: Node) -> bool: return t.get("stage") == 0), destination + " restart restores every damaged target")
	_check(_ray(passage - direction * 7.0, passage).get("collider") == building, destination + " restored front wall has collision")
	var trunk_center := tree.global_position + Vector3.UP * 1.5
	_check(_ray(trunk_center - direction * 2.0, trunk_center + direction * 2.0).get("collider") == tree and _chips_cleared(), destination + " restart restores standing trunk collision and clears chips")
	return true


func _enter(destination: String, vehicle: String) -> void:
	if game.running:
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
	var steps := posmod(RacingGame.VEHICLE_IDS.find(vehicle) - game.vehicle_index, RacingGame.VEHICLE_IDS.size())
	if steps > RacingGame.VEHICLE_IDS.size() / 2:
		for step in RacingGame.VEHICLE_IDS.size() - steps:
			game.hud.vehicle_previous_requested.emit()
	else:
		for step in steps:
			game.hud.vehicle_requested.emit()
	game.hud.open_free_drive_maps()
	game.hud._pages["free_drive_select"].get_node(destination).pressed.emit()
	await _frames(12)
	if not game.car.free_drive_impact.is_connected(_observe_contact):
		game.car.free_drive_impact.connect(_observe_contact)
	_check(game.running and game.free_drive and game.track.name == destination and RacingGame.VEHICLE_IDS[game.vehicle_index] == vehicle, destination + " starts with " + vehicle)


func _house_at(point: Vector2) -> StaticBody3D:
	for building: StaticBody3D in get_nodes_in_group(&"breakable_buildings"):
		if Vector2(building.position.x, building.position.z).distance_to(point) < 0.1:
			return building
	return null


func _stage_car(point: Vector3, direction: Vector3) -> void:
	var ground: float = game.track.ground_height(Vector2(point.x, point.z))
	game.car.global_transform = Transform3D(Basis.looking_at(direction), Vector3(point.x, ground + 0.78, point.z))
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.sleeping = false
	game.car.reset_physics_interpolation()
	await _frames(6)


func _impact(target: StaticBody3D, direction: Vector3, speed: float, runup: float, lateral := 0.0) -> void:
	var start := target.global_position - direction * runup + direction.cross(Vector3.UP) * lateral
	await _stage_car(start, direction)
	watched = target
	hit.clear()
	game.car.linear_velocity = direction * speed
	for tick in 125:
		await physics_frame
		if not hit.is_empty():
			break
	_check(not hit.is_empty(), "%s hits %s at %.1f m/s: %s" % [RacingGame.VEHICLE_NAMES[game.vehicle_index], target.name, speed, hit])
	if not hit.is_empty():
		_check(hit.normal.dot(direction) < -0.6 and hit.point.distance_to(target.global_position) < runup, "Physics reports the contact on the approached face")
	await _frames(2)


func _observe_contact(body: PhysicsBody3D, strength: float, normal: Vector3) -> void:
	if body == watched and hit.is_empty():
		hit = {"strength": strength, "point": game.car._impact_contact, "normal": normal}


func _ray(start: Vector3, end: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start, end)
	query.exclude = [game.car.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(query)


func _accessible_tree(trees: Array[Node]) -> StaticBody3D:
	for tree: StaticBody3D in trees:
		var center := tree.global_position
		if absf(center.x) > 350.0 or absf(center.z) > 350.0:
			continue
		var clear := true
		for dz: float in [-8.0, 8.0]:
			var approach := center + Vector3.BACK * dz
			if absf(game.track.ground_height(Vector2(approach.x, approach.z)) - center.y) > 0.5:
				clear = false
			var at_trunk := center + Vector3.UP * 1.1
			if _ray(at_trunk + Vector3.BACK * dz, at_trunk).get("collider") != tree:
				clear = false
		if clear:
			return tree
	return null


func _tree_test(tree: StaticBody3D, direction: Vector3) -> bool:
	var center := tree.global_position
	var height := center + Vector3.UP * 1.5
	await _impact(tree, direction, 14.0, 7.0)
	_check(tree.get("stage") == 1, "%s starts falling on impact" % tree.get("species"))
	if hit.is_empty():
		return false
	var chip_at_contact := false
	for burst: MultiMeshInstance3D in get_nodes_in_group(&"crash_debris"):
		if burst.visible and burst.multimesh.visible_instance_count > 0 and burst.global_position.distance_to(hit.point) < 0.3:
			chip_at_contact = true
	_check(chip_at_contact, "Chips originate at the measured trunk contact")
	game.hud.pause_requested.emit()
	var paused_pose := tree.transform
	await _frames(90)
	_check(not game.running and tree.get("stage") == 1 and tree.transform.is_equal_approx(paused_pose), "Pause suspends the fall")
	game.hud.start_requested.emit()
	await _frames(120)
	_check(tree.get("stage") == 2 and _ray(height - direction * 2.0, height + direction * 2.0).get("collider") != tree, "Settled trunk clears its previous standing volume")
	var trunk: CollisionShape3D = tree.find_children("*", "CollisionShape3D", false, false)[0]
	var log_center := trunk.global_position
	_check((log_center - center).normalized().dot(direction) > 0.8 and _ray(log_center + Vector3.UP * 2.0, log_center - Vector3.UP).get("collider") == tree, "Settled trunk lies in the travel direction and its new position is solid")
	if DisplayServer.get_name() != "headless":
		var batches: Array = tree.get("batches")
		var matches := true
		for i in batches.size():
			var batch: MultiMeshInstance3D = batches[i]
			var drawn := batch.global_transform * batch.multimesh.get_instance_transform(tree.get("slots")[i])
			var expected: Transform3D = tree.global_transform * tree.get("art_poses")[i]
			matches = matches and drawn.is_equal_approx(expected)
		_check(matches, "Every trunk, canopy and fruit instance follows the fallen collider")
	return true


func _orchard_drive() -> bool:
	var trees := get_nodes_in_group(&"free_drive_trees")
	var first := trees[0] as StaticBody3D
	var second := trees[1] as StaticBody3D
	var direction := first.global_position.direction_to(second.global_position).slide(Vector3.UP).normalized()
	await _impact(first, direction, 10.0, 7.0)
	watched = second
	hit.clear()
	Input.action_press("accelerate")
	for tick in 320:
		await physics_frame
		if not hit.is_empty():
			break
	Input.action_release("accelerate")
	_check(first.get("stage") > 0 and not hit.is_empty() and second.get("stage") > 0, "One mixer drive fells consecutive orchard trees in the same render cell (position %s, second contact %s)" % [game.car.global_position, hit])
	var victims := trees.filter(func(t: Node) -> bool: return t.get("stage") == 0).slice(0, 12)
	for victim: StaticBody3D in victims:
		victim.call("apply_crash_impact", 85000.0, Vector3.RIGHT, victim.global_position + Vector3.UP)
	await _frames(2)
	var bursts := get_nodes_in_group(&"crash_debris")
	var chips := 0
	for burst: MultiMeshInstance3D in bursts:
		if burst.visible:
			chips += burst.multimesh.visible_instance_count
	_check(bursts.size() <= 6 and chips > 0 and chips <= 30 and victims.all(func(t: Node) -> bool: return t.get("stage") == 1), "Twelve new impacts leave %d bursts and %d chips while every tree falls" % [bursts.size(), chips])
	await _stage_car(Layout.AIRFIELD_SPAWN, Vector3.RIGHT)
	var start := game.car.global_position
	Input.action_press("accelerate")
	for tick in 800:
		await physics_frame
		if game.car.global_position.x - start.x > 150.0:
			break
	Input.action_release("accelerate")
	_check(game.car.global_position.x - start.x > 150.0, "Mixer drives 150 metres along the runway (%.1f m, damage %.2f)" % [game.car.global_position.x - start.x, game.car.damage])
	await _stage_car(first.global_position - direction * 8.0, direction)
	_check(_chips_cleared() and first.get("stage") == 2 and second.get("stage") == 2 and victims.all(func(t: Node) -> bool: return t.get("stage") == 2), "Returning to the orchard retains all destroyed trees after the chips expire")
	return true


func _chips_cleared() -> bool:
	for burst: MultiMeshInstance3D in get_nodes_in_group(&"crash_debris"):
		if burst.visible or burst.multimesh.visible_instance_count != 0:
			return false
	return true


func _frames(count: int) -> void:
	for tick in count:
		await physics_frame


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("PASS ", label)
	return ok
