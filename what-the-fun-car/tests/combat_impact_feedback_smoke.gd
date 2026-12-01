extends SceneTree

const PortAlder = preload("res://scripts/port_alder.gd")
const MetroCity = preload("res://scripts/metro_city.gd")
const Building = preload("res://scripts/breakable_building.gd")

var game: RacingGame
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = OS.get_temp_dir().path_join("combat-feedback-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	await _frames(2)
	await _test_flight_layers()
	await _test_driving_layers()
	var record := game.record_path
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	if FileAccess.file_exists(record):
		DirAccess.remove_absolute(record)
	print("Combat impact feedback: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _test_flight_layers() -> void:
	game.hud.selected_flight_map = DrivingHud.Destination.METRO_CITY
	game.hud.flight_requested.emit()
	await _frames(4)
	var flight := game.flight
	if not _check(flight != null and flight._weapons != null, "Flight mode launches with weapon feedback system"):
		return
	var weapons := flight._weapons
	var city := flight.world as MetroCity
	var before_pos := flight.plane.global_position
	var before_vel := flight._velocity
	var fire_pose := flight.plane.global_transform
	weapons.fire(fire_pose, before_vel, false)
	_check(flight.plane.global_position.is_equal_approx(before_pos) and flight._velocity.is_equal_approx(before_vel), "Vehicle cannon firing applies zero backward recoil to aircraft position or velocity")
	var muzzle := weapons.get_node("MuzzleFlash") as Node3D
	var flame_core := muzzle.get_node("FlameCore") as MeshInstance3D
	var halo := muzzle.get_node("Halo") as MeshInstance3D
	var muzzle_light := muzzle.get_node("MuzzleLight") as OmniLight3D
	var shells := weapons.get_node("ShellCasings") as MultiMeshInstance3D
	_check(muzzle.visible and flame_core.visible and muzzle_light.visible and muzzle_light.light_energy > 2.0, "Cannon shot starts stage 1 flame core and muzzle environment light")
	_check(shells.multimesh.visible_instance_count == 1, "Cannon shot ejects a visible brass shell casing")
	var kick := flight._camera_kick_offset()
	_check(kick.length() > 0.04 and kick.length() < 0.25 and kick.normalized().dot(fire_pose.basis.z) > 0.98, "Cannon fire creates a small single-direction camera kick opposite the firing axis")
	_check(game.audio._cannon.playing and not game.audio._casing_delays.is_empty(), "Cannon fire plays firing layer and schedules delayed shell casing sound")
	await _frames(1)
	_check(halo.visible and halo.scale.x > 0.45, "Stage 2 orange muzzle halo expands right after flame core")
	var kick_before_pause := flight._camera_kick_age
	flight.set_paused(true)
	await _frames(6)
	_check(is_equal_approx(flight._camera_kick_age, kick_before_pause), "Pause freezes active flight camera kick")
	flight.set_paused(false)
	await _frames(6)
	_check(not muzzle.visible and is_zero_approx(muzzle_light.light_energy) and flight._camera_kick_offset().is_zero_approx(), "Muzzle flash, muzzle light, and short camera kick all finish cleanly within ~0.1 s")
	var casing_played := false
	for frame in 12:
		if game.audio._casing.playing:
			casing_played = true
			break
		await process_frame
	_check(casing_played, "Shell casing audio layer triggers after cannon fire")
	flight.motion_scale = 0.0
	weapons._cooldown = 0.0
	weapons.fire(flight.plane.global_transform, flight._velocity, false)
	_check(flight._camera_kick_offset().is_zero_approx(), "Camera motion scale 0 suppresses flight camera kick")
	flight.motion_scale = 1.0

	var parked := city.actors.parked_bodies[0]
	var damage := parked.damage
	var original_paint := damage.paint_meshes[0].material_override
	var hit_point := parked.global_position + Vector3(0.0, 0.9, 1.8)
	var cue_hit := parked.apply_crash_impact(damage.cannon_strength(), Vector3.FORWARD, hit_point)
	game.audio.play_impact(4.0, cue_hit)
	var hit_burst := _latest_burst(city)
	var hit_flash := _active_flash(city, damage.chassis.get_instance_id())
	_check(cue_hit == &"drum_hit" and not damage.wrecked, "First cannon impact dents parked vehicle")
	_check(damage.paint_meshes[0].material_override == original_paint and damage.paint_meshes[0].material_overlay != null, "Hit flashes target solid white via material_overlay without altering material_override")
	_check(hit_burst != null and hit_burst.sparks.multimesh.visible_instance_count == PortAlder.ImpactBurst.HIT_SPARKS and hit_burst.light.light_energy > 0.0, "Normal hit spawns directional hit sparks and impact light")
	_check(damage.chassis.position.length() > 0.05 and damage._hitstop > 0.0, "Normal hit applies local hitstop and knockback shudder to target")
	_check(game.audio._hit_layer.playing, "Normal hit triggers dedicated hit audio layer")
	_check(hit_flash != null and hit_flash._duration < 0.08, "Normal hit flash stays brief")
	await _frames(10)
	_check(damage.paint_meshes[0].material_overlay == null and damage.chassis.position.length() < 0.02, "Hit white flash clears and target shudder settles cleanly")

	var pre_wreck_pos := parked.global_position
	var cue_kill := parked.apply_crash_impact(damage.cannon_strength() * 1.5, Vector3.FORWARD, hit_point)
	game.audio.play_impact(12.0, cue_kill)
	var kill_burst := _latest_burst(city)
	var kill_flash := _active_flash(city, damage.chassis.get_instance_id())
	_check(cue_kill == &"drum_break" and damage.wrecked, "Lethal hit wrecks parked vehicle")
	_check(kill_burst != null and kill_burst.sparks.multimesh.visible_instance_count == PortAlder.ImpactBurst.MAX_SPARKS, "Kill spawns denser explosive spark shower than normal hit")
	_check(kill_flash != null and kill_flash._duration > 0.08, "Kill white flash holds longer than normal hit flash")
	_check(damage._hitstop > 0.03 and game.audio._kill_layer.playing, "Kill triggers extended local hitstop and crisp kill audio layer")
	await _frames(1)
	_check(parked.global_position.is_equal_approx(pre_wreck_pos), "Kill local hitstop briefly holds wreck before launch")
	await _frames(12)
	_check(parked.global_position.distance_to(pre_wreck_pos) > 0.5 and parked.global_position.y > pre_wreck_pos.y + 0.15, "After kill hitstop the wrecked vehicle launches away cleanly")

	var building := city.get_node("CityBuildings").get_child(0) as Building
	building.apply_cannon_hit(Vector3.FORWARD, building.global_position + Vector3(0.0, 4.0, building.size.z * 0.5))
	var building_flash := _active_flash(city, building.get_instance_id())
	_check(building_flash != null and building_flash.shell.visible, "Batched building hit triggers pooled white flash shell")

	weapons._cooldown = 0.0
	var drop_origin := Vector3(0.0, city.ground_height(Vector2.ZERO) + 3.0, 0.0)
	weapons.fire(Transform3D(Basis.IDENTITY, drop_origin), Vector3.ZERO, true)
	_check(game.audio._bomb_drop.playing, "Bomb release triggers bomb drop sound layer")
	await _frames(20)
	_check(not weapons._blasts.is_empty() and weapons._blasts[0].light.light_energy > 1.0, "Bomb detonation illuminates surroundings with BlastLight")

	flight.effect_intensity = 0.0
	city.crash_effect_intensity = 0.0
	weapons._cooldown = 0.0
	weapons.fire(flight.plane.global_transform, flight._velocity, false)
	city.spawn_impact_feedback(Vector3.ZERO, Vector3.UP, true, building, Vector3.ONE, Transform3D.IDENTITY)
	_check(not muzzle.visible and shells.multimesh.visible_instance_count == 0 and _visible_feedback_count(city) == 0, "Effect intensity 0 suppresses muzzle flash, shells, sparks, and white flashes")
	flight.effect_intensity = 1.0
	city.crash_effect_intensity = 1.0

	flight.restart(true)
	await _frames(2)
	_check(not muzzle.visible and shells.multimesh.visible_instance_count == 0 and _visible_feedback_count(city) == 0, "Flight restart clears all muzzle, shell, spark, and flash visuals")
	game.toggle_pause()
	(game.hud._pages["flight_pause"].get_node("Garage") as Button).pressed.emit()
	await _frames(4)


func _test_driving_layers() -> void:
	game.hud.free_drive_requested.emit()
	await _frames(15)
	var town := game.track as PortAlder
	if not _check(game.running and town != null, "Free Drive enters Port Alder for driving impact checks"):
		return
	game._on_collision(10.0, Vector3.RIGHT)
	await _frames(1)
	var offset_after_hit := game._impact_offset
	var cam_delta := game.camera.global_position - game._camera_base
	_check(offset_after_hit.length() > 0.08 and offset_after_hit.normalized().dot(Vector3.RIGHT) > 0.99, "Driving collision creates a crisp single-direction camera kick")
	_check(absf(cam_delta.y) < 0.001 and cam_delta.normalized().dot(Vector3.RIGHT) > 0.99, "Driving camera kick applies directly without chaotic vertical wobble")
	await _frames(6)
	_check(game._impact_offset.length() < offset_after_hit.length() * 0.12, "Driving camera kick settles within ~0.09 s")

	var prop := town.road_props[0] as PortAlder.RoadProp
	var prop_point := prop.global_position + Vector3.UP * 0.4
	var hit_cue := String(prop.apply_crash_impact(prop.break_threshold * 0.5, Vector3.FORWARD, prop_point))
	var prop_hit_burst := _latest_burst(town)
	_check(hit_cue.ends_with("_hit") and prop_hit_burst != null and prop_hit_burst.sparks.multimesh.visible_instance_count == PortAlder.ImpactBurst.HIT_SPARKS, "Intact road prop hit triggers hit sparks")
	var break_cue := String(prop.apply_crash_impact(prop.break_threshold * 1.2, Vector3.FORWARD, prop_point))
	var prop_kill_burst := _latest_burst(town)
	_check(break_cue.ends_with("_break") and prop_kill_burst != null and prop_kill_burst.sparks.multimesh.visible_instance_count == PortAlder.ImpactBurst.MAX_SPARKS, "Breaking a road prop triggers full kill spark burst")


func _latest_burst(world: PortAlder) -> PortAlder.ImpactBurst:
	if world._impact_bursts.is_empty():
		return null
	var index := posmod(world._next_impact_burst - 1, world._impact_bursts.size())
	return world._impact_bursts[index]


func _active_flash(world: PortAlder, target_id: int) -> PortAlder.TargetFlash:
	for flash in world._target_flashes:
		if flash.visible and flash.owner_id == target_id:
			return flash
	return null


func _visible_feedback_count(world: PortAlder) -> int:
	var count := 0
	for node: Node3D in get_nodes_in_group(&"impact_feedback"):
		if node.get_parent() == world and node.visible:
			count += 1
	return count


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)
	return condition
