extends SceneTree

const SunlitRoom = preload("res://scripts/sunlit_room.gd")
const Props = preload("res://scripts/sunlit_room_props.gd")
const DestructibleProp = preload("res://scripts/destructible_prop.gd")
const Driver = preload("res://tools/road_input.gd")
const PROP_COUNTS := {
	"AlphabetBlock_": 27, "RoofPrism": 4, "CarpetToyBlockRed": 1, "CardboardArchTunnel": 1,
	"ToyConeTree": 9, "ThreadSpool": 3, "ColoredPencil": 7, "StationeryBox": 1, "GlowingLampOrb": 1,
	"CliffBook": 3, "WondersBook": 1, "SouthStoryBook": 2,
	"TerracottaPot": 2, "WaterGlass": 1, "WindowsillEraser": 1,
}

var game: RacingGame
var record_path := "res://build/sunlit-room-smoke-%d.cfg" % OS.get_process_id()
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
		_verify_carpet_tunnel_and_relic,
		_verify_under_desk_and_ramp3,
		_verify_book_climb_to_windowsill,
		_verify_lookout_and_leap,
		_verify_toys_and_restart,
		_verify_rubble_support,
		_verify_destructible_structures,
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
	print("Sunlit Room: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_picker_and_entry() -> bool:
	game.hud._free_drive_button.pressed.emit()
	await process_frame
	var picker := game.hud._pages.get("free_drive_select") as Control
	if not _check(picker != null and picker.is_visible_in_tree(), "Free Drive picker opens"):
		return false
	var choices: Array[Button] = []
	for node_name: String in ["PortAlder", "CopperBasin", "PinePass", "SunlitRoom", "Garage"]:
		var btn := picker.get_node_or_null(NodePath(node_name)) as Button
		if not _check(btn != null and btn.is_visible_in_tree() and not btn.disabled, "Picker exposes %s" % node_name):
			return false
		_check(Rect2(Vector2.ZERO, picker.size).encloses(btn.get_rect()), "%s fits inside picker" % node_name)
		for prev in choices:
			_check(not prev.get_rect().intersects(btn.get_rect()), "%s and %s do not overlap" % [prev.name, btn.name])
		choices.append(btn)
	await _capture("00-free-drive-picker")
	(picker.get_node("SunlitRoom") as Button).pressed.emit()
	await _frames(35)
	_check(game.free_drive and game.running and game.track is SunlitRoom, "Sunlit Room starts Free Drive")
	_check(game.track.name == "SunlitRoom" and game.track.find_child("SunlitRoomTerrain", false, false) is MeshInstance3D, "Sunlit Room loads terrain mesh")
	_check(game.car.position.distance_to(SunlitRoom.SPAWN) < 1.5 and game.car.grounded, "Sunlit Room starts at grounded spawn")
	_check(game.hud._lap.text == "BLOCK CANYON", "Starts in Block Canyon district", {"district": game.hud._lap.text})
	_check(game.hud._map.street_lines.size() == 4, "Minimap draws all 4 room route lines")
	await _capture("01-spawn-block-canyon")
	var start_pos := game.car.position
	await _accelerate(110)
	_check(start_pos.z - game.car.position.z > 12.0 and game.car.grounded, "Drives smoothly straight ahead from spawn", {"pos": str(game.car.position)})
	return true


func _verify_carpet_tunnel_and_relic() -> bool:
	var room := game.track as SunlitRoom
	await _place_at(Vector3(-66.0, 0.76, 38.0), 0.0)
	_check(game.hud._lap.text == "CARPET MEADOW", "Updates district to Carpet Meadow", {"district": game.hud._lap.text})
	await _capture("02-carpet-meadow-tunnel")
	await _accelerate(240)
	_check(game.car.position.z < -4.0 and game.car.grounded, "Drives cleanly through the cardboard arch tunnel", {"pos": str(game.car.position)})
	_check(room.relics_collected >= 1, "Collects Relic #1 in front of the arch tunnel", {"relics": room.relics_collected})
	return true


func _verify_under_desk_and_ramp3() -> bool:
	var room := game.track as SunlitRoom
	var before_relics := room.relics_collected
	await _place_at(Vector3(94.0, 0.76, 36.0), 0.0)
	_check(game.hud._lap.text == "UNDER-DESK VALLEY", "Updates district to Under-Desk Valley", {"district": game.hud._lap.text})
	await _accelerate(110)
	_check(room.relics_collected > before_relics, "Collects Paperclip Badge relic under desk", {"relics": room.relics_collected})
	before_relics = room.relics_collected
	await _place_at(Vector3(74.0, 0.76, 0.0), 0.0)
	await _capture("03-under-desk-lamp-ramp")
	await _accelerate(210)
	await _frames(20)
	_check(game.car.position.y > 4.9 and game.car.position.z < -34.0 and game.car.grounded, "Climbs Ruler Ramp #3 onto Blue Book plateau", {"pos": str(game.car.position)})
	_check(room.relics_collected > before_relics, "Collects Sunlit Lamp Box relic atop Blue Book", {"relics": room.relics_collected})
	return true


func _verify_book_climb_to_windowsill() -> bool:
	var room := game.track as SunlitRoom
	await _place_at(Vector3(14.0, 0.76, 12.0), 0.0)
	await _capture("04-ruler-ramp-1")
	await _accelerate(225)
	_check(game.car.position.y > 4.9 and game.car.position.z < -22.0 and game.car.grounded, "Climbs Ruler Ramp #1 onto Red Book", {"pos": str(game.car.position)})
	_check(game.hud._lap.text == "BOOK MOUNTAIN RUINS", "Updates district to Book Mountain Ruins", {"district": game.hud._lap.text})
	await _place_at(Vector3(14.0, 5.36, -40.0), PI * 0.5)
	await _accelerate(220)
	_check(game.car.position.y > 7.9 and game.car.position.x < -16.0 and game.car.grounded, "Climbs Book Bridge Ramp onto STAR ATLAS", {"pos": str(game.car.position)})
	await _place_at(Vector3(-34.0, 8.36, -42.0), 0.0)
	await _capture("05-star-atlas-ramp-2")
	await _accelerate(250)
	_check(game.car.position.y > Props.SILL_Y + 0.2 and game.car.position.z < Props.SILL_Z_FRONT and game.car.grounded, "Climbs Ruler Ramp #2 onto Sunlit Windowsill", {"pos": str(game.car.position)})
	_check(game.hud._lap.text == "SUNLIT WINDOWSILL", "Updates district to Sunlit Windowsill", {"district": game.hud._lap.text})
	_check(room.visited_zones.size() == SunlitRoom.TOTAL_ZONES, "Records all 5 zones visited", {"zones": room.visited_zones.keys()})
	await _capture("06-sunlit-windowsill")
	return true


func _verify_lookout_and_leap() -> bool:
	var room := game.track as SunlitRoom
	await _place_at(Vector3(-24.0, Props.SILL_Y + 0.76, -94.0), -2.35)
	await _frames(8)
	if not game.running:
		game.start_run()
		await _frames(4)
	_check(room.near_lookout(game.car.global_position), "Detects proximity to Windowsill Lookout cone")
	_check(game.hud._work_button.visible and game.hud._work_button.text.contains("PANORAMA"), "Shows PANORAMA context action at lookout", {"button": game.hud._work_button.text})
	await _capture("07-windowsill-panorama")
	game.hud.work_requested.emit()
	await _frames(4)
	_check(game.hud._overlay_kind == "photo" and not game.running, "PANORAMA action opens Photo Mode")
	game.hud.close_orbit()
	await process_frame
	game.start_run()
	await _frames(4)
	await _place_at(Vector3(-24.0, Props.SILL_Y + 0.76, -92.0), PI)
	await _accelerate(160)
	await _frames(60)
	_check(game.car.position.y < 9.0 and game.car.damage < 1.0 and game.car.grounded, "Leaping off the Sunlit Windowsill lands drivable without wrecking", {"pos": str(game.car.position), "damage": game.car.damage})
	return true


func _verify_toys_and_restart() -> bool:
	var room := game.track as SunlitRoom
	var marble := room._loose_toys[0]
	var start_origin := room._loose_toy_starts[0].origin
	await _place_at(Vector3(-2.0, 0.76, 58.0), 0.0)
	await _accelerate(120)
	_check(marble.global_position.distance_to(start_origin) > 1.0, "Car rolls loose glass marble across floor", {"moved_m": marble.global_position.distance_to(start_origin)})
	await _capture_overview()
	if game.running:
		game.toggle_pause()
		await process_frame
	game.hud.restart_requested.emit()
	await _frames(95)
	_check(game.running and game.car.position.distance_to(SunlitRoom.SPAWN) < 1.5, "Restart returns car to spawn")
	_check(room.relics_collected == 0 and room.visited_zones.size() == 1, "Restart resets relics and zone discovery")
	_check(marble.global_position.distance_to(start_origin) < 0.3 and game.car.damage == 0.0, "Restart restores loose toys and clears car damage")
	return true


func _verify_rubble_support() -> bool:
	var room := game.track as SunlitRoom
	var box := room.get_node("UnderDeskValley/StationeryBox") as DestructibleProp
	var nudges_stayed_gentle := true
	for i in 50:
		var cue := box.apply_crash_impact(box.break_strength * 0.10, Vector3.FORWARD, box.global_position)
		nudges_stayed_gentle = nudges_stayed_gentle and cue == &"crate_hit"
	_check(nudges_stayed_gentle and box.damage_stage == 0, "Fifty light nudges still sound like contact without damaging the box")

	var base := room.get_node("SouthWallToys/AlphabetBlock_U") as DestructibleProp
	var upper := room.get_node("SouthWallToys/AlphabetBlock_C") as DestructibleProp
	var roof := room.get_node("SouthWallToys/RoofPrism") as DestructibleProp
	_check(roof.apply_cannon_hit(Vector3.DOWN, roof.global_position) == &"crate_hit", "First cannon hit cracks the supported roof")
	_check(roof.apply_cannon_hit(Vector3.DOWN, roof.global_position) == &"crate_break", "Second cannon hit shatters the supported roof")
	await _frames(3)
	var bounds := _rubble_bounds(roof)
	_check(upper.damage_stage == 0 and absf(bounds.position.y - 16.0) < 0.1, "Roof rubble lands on the intact upper block", {"rubble_y": bounds.position.y})
	for hit in 2:
		upper.apply_cannon_hit(Vector3.DOWN, upper.global_position)
	await _frames(3)
	var roof_bounds := _rubble_bounds(roof)
	var block_bounds := _rubble_bounds(upper)
	_check(base.damage_stage == 0 and absf(roof_bounds.position.y - 8.0) < 0.1 and absf(block_bounds.position.y - 8.0) < 0.1, "Both rubble piles settle onto the remaining block", {"roof_y": roof_bounds.position.y, "block_y": block_bounds.position.y})
	base.apply_crash_impact(base.break_strength, Vector3.DOWN, base.global_position)
	await _frames(3)
	_check(_rubble_bounds(roof).end.y < 0.8 and _rubble_bounds(upper).end.y < 0.8, "Collapsing the bottom block drops both already-shattered piles to the room floor")

	var eraser := room.get_node("SunlitWindowsill/WindowsillEraser") as DestructibleProp
	var eraser_start := eraser.global_position
	eraser.global_position.z = Props.SILL_Z_FRONT - 0.4
	await _frames(2)
	_check(eraser.apply_cannon_hit(Vector3.BACK, eraser.global_position) == &"crate_break", "One cannon shot breaks the eraser at the windowsill edge")
	await _frames(3)
	var eraser_bounds := _rubble_bounds(eraser)
	_check(eraser_bounds.position.y >= Props.SILL_Y - 0.1, "Every eraser shard stays on the windowsill", {"bounds": eraser_bounds})

	var arch := room.get_node("CarpetMeadow/CardboardArchTunnel") as DestructibleProp
	var cone := room.get_node("CarpetMeadow/ToyConeTree") as DestructibleProp
	var pencil := room.get_node("BlockCanyon/ColoredPencil4") as DestructibleProp
	var book := room.get_node("BookMountainRuins/CliffBookBase") as DestructibleProp
	for entry: Array in [[arch, &"wall_hit", &"wall_collapse"], [book, &"wall_hit", &"wall_collapse"], [cone, &"trunk_hit", &"trunk_break"], [pencil, &"trunk_hit", &"trunk_break"]]:
		var target: DestructibleProp = entry[0]
		_check(target.apply_crash_impact(0.0, Vector3.DOWN, target.global_position) == entry[1], "%s uses its material's impact cue" % target.name)
		_check(target.apply_crash_impact(target.break_strength, Vector3.DOWN, target.global_position) == entry[2], "%s uses its material's break cue" % target.name)
	await _frames(3)
	var arch_bounds := _rubble_bounds(arch)
	var book_bounds := _rubble_bounds(book)
	var cone_vertices := (cone.rubble.mesh as ArrayMesh).surface_get_array_len(0)
	_check((arch.rubble.mesh as ArrayMesh).surface_get_array_len(0) >= cone_vertices * 2 and (book.rubble.mesh as ArrayMesh).surface_get_array_len(0) >= cone_vertices * 2, "Large structures scatter at least twice as many shards as a cone tree")
	_check(arch_bounds.size.x > 14.0 and book_bounds.size.x > 23.0 and arch_bounds.size.y > 0.7 and book_bounds.size.y > 0.7, "Large rubble piles spread across the original footprints at a drivable height", {"arch": arch_bounds.size, "book": book_bounds.size})

	eraser.global_position = eraser_start
	room.reset_road_props()
	await _frames(3)
	return true


func _rubble_bounds(prop: DestructibleProp) -> AABB:
	return prop.rubble.global_transform * prop.rubble.get_aabb()


func _verify_destructible_structures() -> bool:
	var room := game.track as SunlitRoom
	var targets := get_nodes_in_group(&"sunlit_room_destructibles")
	var poses: Dictionary[Node3D, Transform3D] = {}
	for prefix: String in PROP_COUNTS:
		var matching := targets.filter(func(body: Node) -> bool: return String(body.name).begins_with(prefix))
		_check(matching.size() == PROP_COUNTS[prefix], "All %d %s targets are destructible" % [PROP_COUNTS[prefix], prefix])
	for prop: DestructibleProp in targets:
		poses[prop] = prop.global_transform
	_check(targets.size() == 64 and targets.all(func(body: Node) -> bool: return body.is_in_group(&"breakable_buildings")), "All 64 room targets are exposed to scenery impacts")

	var block := room.get_node("BlockCanyon/AlphabetBlock_W") as DestructibleProp
	var upper := room.get_node("BlockCanyon/AlphabetBlock_M") as DestructibleProp
	var roof := room.get_node("BlockCanyon/RoofPrism") as DestructibleProp
	var roof_ray := PhysicsRayQueryParameters3D.create(roof.global_position + Vector3.UP * 6.0, roof.global_position - Vector3.UP)
	var space := room.get_world_3d().direct_space_state
	_check(space.intersect_ray(roof_ray).get("collider") == roof, "Roof prism has a solid collision hull")
	await _prop_impact(block, Vector3(-29.0, 0.76, 22.0), -PI * 0.5, 8.0)
	_check(block.damage_stage == 1 and block.intact_visual.visible and block.intact_visual.transform != Transform3D.IDENTITY, "First block strike dents and tilts the intact block")
	_check(get_nodes_in_group(&"crash_debris").any(func(chips: Node3D) -> bool: return chips.visible), "Damaged block throws visible chips")
	await _prop_impact(block, Vector3(-29.0, 0.76, 22.0), -PI * 0.5, 13.0)
	_check([block, upper, roof].all(_has_collapsed) and space.intersect_ray(roof_ray).is_empty(), "Cumulative impact collapses the base, the supported block and its roof")
	var remaining_support := room.get_node("BlockCanyon/AlphabetBlock_W2") as DestructibleProp
	remaining_support.apply_crash_impact(remaining_support.break_strength, Vector3.UP, remaining_support.global_position)
	await _frames(3)
	for prop: DestructibleProp in [upper, roof]:
		var rubble_bounds := _rubble_bounds(prop)
		_check(rubble_bounds.position.y >= -0.01 and rubble_bounds.end.y < 0.8, "%s rubble falls onto the room floor after both supports break" % prop.name)

	var sill := Props.SILL_Y + 0.76
	var impacts := [
		["CarpetMeadow/CarpetToyBlockRed", Vector3(-93.9, 0.76, -27.15), 0.14, 22.0],
		["CarpetMeadow/CardboardArchTunnel", Vector3(-85.0, 0.76, 8.0), -PI * 0.5, 21.0],
		["CarpetMeadow/ToyConeTree", Vector3(-51.0, 0.76, 34.0), 0.0, 11.0],
		["CarpetMeadow/ThreadSpool", Vector3(-98.0, 0.76, 26.0), 0.0, 21.0],
		["BlockCanyon/ColoredPencil4", Vector3(38.0, 0.76, 47.0), 0.0, 12.0],
		["UnderDeskValley/GlowingLampOrb", Vector3(93.0, 0.76, -6.0), 0.0, 21.0],
		["UnderDeskValley/StationeryBox", Vector3(88.0, 0.76, 24.0), 0.0, 21.0],
		["BookMountainRuins/CliffBookBase", Vector3(16.0, 0.76, -70.0), -PI * 0.5, 22.0, 2],
		["UnderDeskValley/WondersBookLeaning/WondersBook", Vector3(105.0, 0.76, 29.0), -PI * 0.5, 22.0, 3],
		["SouthWallToys/SouthStoryBookBase", Vector3(-68.0, 0.76, 78.0), PI, 22.0, 2],
		["SunlitWindowsill/TerracottaPot", Vector3(29.0, sill, -101.0), PI * 0.5, 22.0],
		["SunlitWindowsill/TerracottaPot2", Vector3(62.0, sill, -103.0), -PI * 0.5, 22.0],
		["SunlitWindowsill/WaterGlass", Vector3(-49.0, sill, -101.0), PI * 0.5, 12.0],
		["SunlitWindowsill/WindowsillEraser", Vector3(-71.0, sill, -92.0), PI * 0.5, 12.0],
	]
	for entry: Array in impacts:
		var target := room.get_node_or_null(entry[0]) as DestructibleProp
		if not _check(target != null, "Road impact target %s is present" % entry[0]):
			continue
		var passes: int = entry[4] if entry.size() == 5 else 1
		for i in passes:
			if target.damage_stage == 2:
				break
			await _prop_impact(target, entry[1], entry[2], entry[3])
			if i == 0 and passes > 1:
				_check(target.damage_stage == 1, "%s remains dented after the first hit" % target.name)
		_check(_has_collapsed(target), "%s shatters with low rubble and its original colliders disabled" % target.name)
		if target.name == "CarpetToyBlockRed":
			await _accelerate(230)
			_check(game.car.global_position.z < -48.0 and game.car.grounded, "Pickup drives through the smashed carpet block", {"position": game.car.global_position, "damage": game.car.damage})

	for book_name: String in ["CliffBookMid", "CliffBookTop", "SouthStoryBookTop"]:
		var book := room.find_child(book_name, true, false) as DestructibleProp
		_check(_has_collapsed(book), "%s collapses after its supporting book breaks" % book_name)
	var lamp := room.get_node("UnderDeskValley/GlowingLampOrb") as DestructibleProp
	_check(not lamp.light.visible, "Shattered lamp switches its light off")
	for target: DestructibleProp in targets:
		if target.damage_stage != 2:
			target.apply_crash_impact(target.break_strength, Vector3.FORWARD, target.global_position)
	await _frames(2)
	_check(targets.all(_has_collapsed), "Every remaining room target shatters and leaves non-solid rubble")
	for name: String in ["RoomFloorBody", "WindowsillDeckBody", "RedBookPlateauBody", "BotanyBaseBookBody", "StarAtlasBookBody", "BlueBookPlateauBody",
			"RulerRamp1Body", "BookBridgeRampBody", "RulerRamp2Body", "RulerRamp3Body", "SouthWallBody", "DeskTabletopBody"]:
		var protected := room.find_child(name, true, false) as StaticBody3D
		_check(protected != null and not protected.is_in_group(&"breakable_buildings") and protected.get_child(0) is CollisionShape3D and not protected.get_child(0).disabled, "%s remains solid" % name)

	game.hud.restart_requested.emit()
	await _frames(10)
	var restored := 0
	for target: DestructibleProp in targets:
		if (target.damage_stage == 0 and target.rubble == null and target.intact_visual.visible
				and target.intact_visual.transform == Transform3D.IDENTITY and target.global_transform == poses[target]
				and _hulls_disabled(target, false)):
			restored += 1
	_check(restored == targets.size() and lamp.light.visible and space.intersect_ray(roof_ray).get("collider") == roof, "Restart restores all 64 poses, meshes, colliders and the lamp light", {"restored": restored})
	return true


func _prop_impact(target: DestructibleProp, start: Vector3, yaw: float, speed: float) -> void:
	game.car.repair_damage()
	await _place_at(start, yaw)
	var hits: Array[float] = []
	var observe := func(body: PhysicsBody3D, strength: float, _normal: Vector3) -> void:
		if body == target:
			hits.append(strength)
	game.car.free_drive_impact.connect(observe)
	game.car.linear_velocity = Basis(Vector3.UP, yaw) * Vector3.FORWARD * speed
	for tick in 100:
		await physics_frame
		if not hits.is_empty():
			break
	game.car.free_drive_impact.disconnect(observe)
	_check(not hits.is_empty(), "Road collision reaches %s at %.0f m/s" % [target.name, speed], {"strength": hits, "position": game.car.global_position})
	await _frames(2)


func _has_collapsed(target: DestructibleProp) -> bool:
	return target.damage_stage == 2 and not target.intact_visual.visible and target.rubble != null and target.rubble.mesh.get_surface_count() == 1 and _hulls_disabled(target, true)


func _hulls_disabled(target: DestructibleProp, disabled: bool) -> bool:
	var hulls := target.find_children("*", "CollisionShape3D", false, false)
	return not hulls.is_empty() and hulls.all(func(hull: CollisionShape3D) -> bool: return hull.disabled == disabled)


func _verify_aircraft_taxi() -> bool:
	if game.running:
		game.toggle_pause()
		await process_frame
	game.hud.selection_requested.emit()
	await process_frame
	await _capture("09-sunlit-garage-ticket")
	var target := RacingGame.VEHICLE_IDS.find("airfield_plane")
	while game.vehicle_index != target:
		game.hud.vehicle_requested.emit()
		await process_frame
	game.hud._drive_button.pressed.emit()
	await _frames(35)
	var before := game.car.global_position
	_check(game.car.is_aircraft and game.car.grounded and before.distance_to(SunlitRoom.AIRFIELD_SPAWN) < 1.5, "Aircraft starts grounded at clear runway floor spawn", {"pos": str(before)})
	await _accelerate(150)
	_check(before.z - game.car.global_position.z > 14.0 and game.car.grounded, "Aircraft taxis smoothly across the room floor", {"dist": before.z - game.car.global_position.z})
	return true


func _capture_overview() -> void:
	if pictures_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var saved_cam := game.camera.global_transform
	var saved_fov := game.camera.fov
	game.set_process(false)
	game.camera.fov = 58.0
	game.camera.global_position = Vector3(-92.0, 56.0, 86.0)
	game.camera.look_at(Vector3(10.0, 8.0, -34.0), Vector3.UP)
	await _capture("08-room-overview")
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
	await _frames(20)


func _accelerate(count: int) -> void:
	if not game.running and game._started:
		game.start_run()
	var throttle := Driver.cruise_action(game.car)
	Input.action_press(throttle)
	for i in count:
		if not game.running and game._started:
			game.start_run()
		await physics_frame
	Input.action_release(throttle)


func _frames(count: int) -> void:
	for i in count:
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
