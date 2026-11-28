extends SceneTree

var passed := 0
var failed := 0
var game: Node
var runner: CharacterBody3D
var course: Node3D
var ticks := 0
var landings: Dictionary = {}
var recoveries: Dictionary = {}
var carried: Dictionary = {}
var restored_crumble := false
var reloaded_midrun := false
var boosted := false
var checked_drum := false
var checked_pulse := false
var checked_belts: Dictionary = {}
var retry_counts: Dictionary = {}
var drive_updates := 0
var binary_only := true
var max_yaw_step := 0.0
var save_file := OS.get_temp_dir().path_join("plane_jump_course_playthrough_%s.cfg" % OS.get_process_id())

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var measured: Variant = await measure_jump()
	expect(measured == true, "jump measurement completed without a runtime error")
	await check_legacy_saves()
	var complete: Variant = await play_course()
	expect(complete == true, "playthrough completed without a runtime error")
	await close_game()
	if FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file))
	expect(binary_only, "pilot uses only digital forward, back and release inputs")
	expect(max_yaw_step <= 2.1 / 60.0 + 0.00001, "pilot turns within keyboard angular speed")
	print("PILOT INPUT: %d binary drive updates, maximum yaw step %.5f radians; retries %s" % [drive_updates, max_yaw_step, retry_counts])
	print("PLAYTHROUGH RESULTS: %d passed, %d failed; %d unique pad landings, %d checkpoint recoveries, %d physics ticks" % [passed, failed, landings.size(), recoveries.size(), ticks])
	quit(1 if failed > 0 else 0)

func expect(condition: bool, label: String) -> bool:
	if condition:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		push_error("FAIL " + label)
	return condition

func tick() -> void:
	await physics_frame
	ticks += 1
	await process_frame

func aim(point: Vector3, drive := 1.0) -> void:
	var direction := point - runner.global_position
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		var yaw := atan2(-direction.x, -direction.z)
		var step := clampf(wrapf(yaw - runner.rotation.y, -PI, PI), -2.1 / 60.0, 2.1 / 60.0)
		max_yaw_step = maxf(max_yaw_step, absf(step))
		runner.turn_view(step, 0.0)
	runner.drive = drive
	binary_only = binary_only and drive in [-1.0, 0.0, 1.0]
	drive_updates += 1

func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func pad_extent(pad: PhysicsBody3D, direction: Vector3, margin: float) -> float:
	var footprint: Vector2 = pad.get_meta("footprint")
	if pad.get_meta("kind") == &"drum":
		return footprint.x * 0.5 - margin
	var half := footprint * 0.5 - Vector2.ONE * margin
	var x_extent := half.x / absf(direction.x) if absf(direction.x) > 0.001 else INF
	var z_extent := half.y / absf(direction.z) if absf(direction.z) > 0.001 else INF
	return minf(x_extent, z_extent)

func measure_jump() -> bool:
	var fixture := Node3D.new()
	var floor_body := StaticBody3D.new()
	floor_body.set_meta("index", 0)
	var shape := BoxShape3D.new()
	shape.size = Vector3(80.0, 0.7, 80.0)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = -0.35
	floor_body.add_child(collider)
	fixture.add_child(floor_body)
	runner = load("res://runner.gd").new()
	runner.active = true
	fixture.add_child(runner)
	root.add_child(fixture)
	for frame in range(10):
		await tick()
	runner.drive = 1.0
	for frame in range(60):
		await tick()
	expect(is_equal_approx(runner.velocity.length(), 7.5), "run-up reaches 7.5 m/s")
	var launch := runner.global_position
	var apex := launch.y
	var flight_ticks := 0
	runner.press_jump()
	for frame in range(120):
		await tick()
		flight_ticks += 1
		apex = maxf(apex, runner.global_position.y)
		if runner.is_on_floor() and flight_ticks > 2:
			break
	var airtime := flight_ticks / 60.0
	var reach := flat_distance(launch, runner.global_position)
	print("MEASURED JUMP: airtime %.3fs apex %.3fm reach %.3fm" % [airtime, apex - launch.y, reach])
	expect(airtime > 0.75 and airtime < 0.88, "top-speed jump airtime")
	expect(apex - launch.y > 1.6 and apex - launch.y < 1.85, "top-speed jump apex")
	expect(reach > 5.6 and reach < 6.5, "top-speed jump reach")
	fixture.queue_free()
	await process_frame
	return true

func play_course() -> bool:
	await open_game()
	expect(game.state == &"menu", "scene opens at menu")
	expect(course.checkpoints.size() == 48, "route contains exactly 48 checkpoints")
	expect(game.hud._total == 48 and game.hud._description.text.contains("48"), "title shows the full 48-level route")
	var titles: Dictionary = {}
	var finishes := 0
	for title: String in course.sector_titles:
		titles[title] = true
	for pad: PhysicsBody3D in course.pads:
		if pad.get_meta("kind") == &"finish":
			finishes += 1
	expect(titles.size() == 48, "all 48 levels have distinct names")
	expect(finishes == 1 and course.pads[-1].get_meta("kind") == &"finish", "one terminal finish after level 48")
	expect(game.route == &"sky", "Skyway is the default route")
	game.hud._magma_button.pressed.emit()
	expect(game.route == &"magma" and game.course.route == &"magma" and game.hud._magma_button.button_pressed, "title selector switches the 3D course and theme to Magma")
	var caldera: WorldEnvironment = game.airfield.get_node(^"CalderaTwilight")
	expect(caldera.environment.sky.sky_material.panorama.resource_path == "res://art/world/magma-caldera.jpg", "Magma preview uses the imported panorama")
	game.hud._sky_button.pressed.emit()
	course = game.course
	expect(game.state == &"menu" and course.route == &"sky" and game.hud._sky_button.button_pressed, "title selector restores the Skyway preview")
	game.hud.play_requested.emit()
	for frame in range(120):
		await tick()
		if runner.is_on_floor():
			break
	if not expect(game.state == &"run" and runner.floor_index == 0, "play action starts on first pad"):
		return false
	game.hud.pause_requested.emit()
	expect(game.state == &"pause" and game.hud._magma_button.visible, "pause card offers the route selector")
	game.hud._magma_button.pressed.emit()
	expect(game.state == &"menu" and game.route == &"magma" and not runner.active, "switching from pause previews the other route")
	game.hud._sky_button.pressed.emit()
	course = game.course
	game.hud.play_requested.emit()
	for frame in range(120):
		await tick()
		if runner.is_on_floor() and runner.floor_index == 0:
			break
	if not expect(game.state == &"run" and runner.floor_index == 0, "switching back continues Skyway at its saved post"):
		return false
	landings[0] = true
	if not await force_fall(0):
		return false
	recoveries[0] = true
	var target := 1
	while target < course.pads.size():
		if not await cross_to(target):
			retry_counts[target] = int(retry_counts.get(target, 0)) + 1
			if retry_counts[target] > 2:
				expect(false, "transition %d exhausted two real checkpoint retries" % target)
				return false
			print("RETRY transition %d from checkpoint %d" % [target, game.checkpoint + 1])
			if not await recover_from_fall():
				return false
			target = course.checkpoints[game.checkpoint] + 1
			continue
		landings[target] = true
		if not expect(runner.floor_index == target, "physical landing on pad %d" % target):
			return false
		var kind: StringName = course.pads[target].get_meta("kind")
		if kind in [&"shuttle", &"lift", &"orbit"] and not carried.has(kind):
			if not await check_carry(target):
				return false
			carried[kind] = true
		if kind == &"drum" and not checked_drum:
			check_round_shape(target)
			checked_drum = true
		if kind == &"belt":
			var sign_key := signf(float(course.pads[target].get_meta("belt_speed")))
			if not checked_belts.has(sign_key):
				if not await check_belt(target):
					return false
				checked_belts[sign_key] = true
		if kind == &"pulse" and not checked_pulse:
			if not await check_pulse(target):
				return false
			checked_pulse = true
			target = course.checkpoints[game.checkpoint] + 1
			continue
		if kind == &"crumble" and not restored_crumble:
			if not await check_crumble(target):
				return false
			restored_crumble = true
			target = course.checkpoints[game.checkpoint] + 1
			continue
		if target in course.checkpoints and not recoveries.has(target) and target < course.pads.size() - 1:
			expect(game.hud._progress_number.text == "%02d / 48" % (game.checkpoint + 1), "HUD reports post %02d of 48" % (game.checkpoint + 1))
			if not await force_fall(target):
				return false
			recoveries[target] = true
			if game.checkpoint == course.checkpoints.size() / 2 and not reloaded_midrun:
				if not await reload_at_post(game.checkpoint):
					return false
				reloaded_midrun = true
		target += 1
	expect(boosted, "spring jump reaches its measured boosted apex")
	expect(checked_drum and checked_pulse and checked_belts.size() == 2 and carried.has(&"orbit"), "all new obstacle behaviors covered")
	expect(recoveries.size() == 48, "fall and respawn verified at all 48 checkpoints")
	expect(game.state == &"finish", "last pad completes the course")
	expect(game.hud._instruction.text == "48 / 48  MAIL POSTS", "completion card reports all 48 posts")
	expect(landings.size() == course.pads.size(), "every authored pad reached by collision")
	await close_game()
	await open_game()
	expect(game.state == &"finish", "fresh scene reads completed course from disk")
	expect(flat_distance(runner.global_position, course.pads[-1].global_position) < 0.1, "fresh completed scene opens on finish pad")
	game.replay()
	for frame in range(30):
		await tick()
	expect(game.state == &"run" and game.checkpoint == 0, "replay starts a new run")
	expect(runner.floor_index == 0, "replay physically returns to first pad")
	return true

func open_game() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = save_file
	root.add_child(game)
	await process_frame
	runner = game.runner
	course = game.course

func close_game() -> void:
	if not is_instance_valid(game):
		return
	for player: AudioStreamPlayer in game.find_children("*", "AudioStreamPlayer"):
		player.stop()
		player.stream = null
	await process_frame
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	game = null
	runner = null
	course = null

func reload_at_post(post: int) -> bool:
	await close_game()
	await open_game()
	if not expect(game.state == &"menu" and game.checkpoint == post, "fresh scene reads middle checkpoint %d from disk" % post):
		return false
	game.hud.play_requested.emit()
	for frame in range(120):
		await tick()
		if runner.is_on_floor():
			break
	return expect(game.state == &"run" and runner.floor_index == course.checkpoints[post], "continue physically resumes on saved middle checkpoint")

func check_carry(index: int) -> bool:
	runner.drive = 0.0
	for frame in range(15):
		await tick()
	var pad: PhysicsBody3D = course.pads[index]
	var origin := runner.global_position
	var platform_origin := pad.global_position
	for frame in range(180):
		await tick()
		if (pad.global_position - platform_origin).length() > 0.15:
			break
	var player_delta := runner.global_position - origin
	var platform_delta := pad.global_position - platform_origin
	print("CARRY pad %d: platform %s runner %s" % [index, platform_delta, player_delta])
	return expect(platform_delta.length() > 0.03 and (player_delta - platform_delta).length() < 0.15 and runner.floor_index == index, "%s carries standing runner" % pad.get_meta("kind"))

func check_crumble(index: int) -> bool:
	runner.drive = 0.0
	var pad: PhysicsBody3D = course.pads[index]
	var vanished := false
	var recovered := false
	for frame in range(500):
		await tick()
		if pad.get_meta("crumble_state") == &"gone":
			vanished = not pad.visible and pad.collision_layer == 0
		if vanished and runner.is_on_floor() and runner.floor_index == course.checkpoints[game.checkpoint]:
			recovered = true
			break
	expect(vanished, "crumble pad disappears after standing on it")
	expect(recovered, "crumble fall returns to the current checkpoint")
	return expect(pad.visible and pad.collision_layer == 1 and pad.get_meta("crumble_state") == &"idle", "missing crumble pad restores after falling")

func cross_to(index: int) -> bool:
	var source: PhysicsBody3D = course.pads[index - 1]
	var target: PhysicsBody3D = course.pads[index]
	var jumped := false
	var airborne := false
	var launch_height := 0.0
	var apex := 0.0
	var input_hold := 0
	var air_drive := 1.0
	var belt_departure_selected := false
	for frame in range(1080):
		if game.state == &"finish":
			return index == course.pads.size() - 1
		if runner.floor_index == index and runner.is_on_floor():
			runner.drive = 0.0
			if source.get_meta("kind") == &"spring":
				print("SPRING pad %d measured apex %.3fm" % [index - 1, apex - launch_height])
				if apex - launch_height > 3.1:
					boosted = true
			return true
		var direction := target.global_position - source.global_position
		direction.y = 0.0
		direction = direction.normalized()
		var takeoff := source.global_position + direction * pad_extent(source, direction, 0.35)
		var landing := target.global_position - direction * pad_extent(target, direction, 0.8)
		if not jumped:
			var ready := true
			if target.get_meta("kind") == &"belt" and index + 1 < course.pads.size() and course.pads[index + 1].get_meta("kind") == &"pulse" and not belt_departure_selected:
				var local_footprint: Vector2 = target.get_meta("local_footprint")
				var approach_time := flat_distance(runner.global_position, takeoff) / 7.5 + 0.1
				var belt_time := (local_footprint.y - 1.15) / (7.5 + float(target.get_meta("belt_speed")))
				var arrival: float = course.pulse_phase(course.pads[index + 1], approach_time + 1.66 + belt_time)
				ready = arrival > 0.30 and arrival < 0.42
				if ready:
					belt_departure_selected = true
					print("BELT TIMING pad %d: stable departure predicts pulse %d arrival phase %.3f" % [index, index + 1, arrival])
			if target.get_meta("kind") == &"pulse":
				var arrival: float = course.pulse_phase(target, 1.05)
				ready = arrival > 0.03 and arrival < 0.48 and target.collision_layer == 1
			if not ready:
				takeoff = source.global_position
			var approach_distance := flat_distance(runner.global_position, takeoff)
			var steering := takeoff if approach_distance > 0.28 else runner.global_position + direction * 2.0
			var toward := steering - runner.global_position
			var yaw := atan2(-toward.x, -toward.z)
			var aligned := absf(wrapf(yaw - runner.rotation.y, -PI, PI)) < 0.15
			var drive := 1.0 if aligned and approach_distance > 0.28 else 0.0
			if not ready and source.get_meta("kind") == &"belt":
				var belt_forward := Vector3.FORWARD.rotated(Vector3.UP, float(source.get_meta("course_yaw")))
				steering = runner.global_position + belt_forward * 2.0
				var displacement := (source.global_position - runner.global_position).dot(belt_forward)
				drive = signf(displacement) if absf(displacement) > 0.16 else 0.0
			aim(steering, drive)
			if ready and aligned and approach_distance < 0.35 and runner.is_on_floor():
				runner.drive = 1.0
				runner.press_jump()
				jumped = true
				launch_height = runner.global_position.y
				apex = launch_height
		else:
			var height := runner.global_position.y - target.global_position.y
			var discriminant := runner.velocity.y * runner.velocity.y + 42.0 * height
			var remaining := (runner.velocity.y + sqrt(maxf(0.0, discriminant))) / 21.0
			if input_hold <= 0:
				var needed := flat_distance(runner.global_position, landing) / maxf(0.08, remaining)
				var toward := landing - runner.global_position
				toward.y = 0.0
				var projected := Vector3(runner.velocity.x, 0.0, runner.velocity.z).dot(toward.normalized())
				air_drive = 1.0 if needed > projected - 0.25 and flat_distance(runner.global_position, landing) > 0.18 else 0.0
				input_hold = 6
			aim(landing, air_drive)
			input_hold -= 1
			apex = maxf(apex, runner.global_position.y)
		if not runner.is_on_floor():
			airborne = true
		await tick()
		if airborne and runner.is_on_floor() and runner.floor_index != index - 1 and runner.floor_index != index:
			break
		if runner.global_position.y < source.global_position.y - 5.0 or (jumped and airborne and runner.floor_index == index - 1 and runner.is_on_floor()):
			break
	runner.drive = 0.0
	print("FAILED ATTEMPT transition %d → %d: source %s target %s runner %s floor %d velocity %s jumped %s" % [index - 1, index, source.global_position, target.global_position, runner.global_position, runner.floor_index, runner.velocity, jumped])
	return false

func recover_from_fall() -> bool:
	var checkpoint_pad: int = course.checkpoints[game.checkpoint]
	var pad: PhysicsBody3D = course.pads[checkpoint_pad]
	var destination := pad.global_position + Vector3(50.0, 0.0, 0.0).rotated(Vector3.UP, float(pad.get_meta("course_yaw")))
	for frame in range(900):
		if runner.is_on_floor() and runner.floor_index == checkpoint_pad:
			runner.drive = 0.0
			return true
		if runner.is_on_floor():
			aim(destination)
		else:
			runner.drive = 0.0
		await tick()
	return expect(false, "failed attempt physically returns to its checkpoint")

func force_fall(checkpoint: int) -> bool:
	var pad: PhysicsBody3D = course.pads[checkpoint]
	var destination := pad.global_position + Vector3(50.0, 0.0, 0.0).rotated(Vector3.UP, float(pad.get_meta("course_yaw")))
	var left_pad := false
	var airborne_frames := 0
	var fall_frames := 0
	var depth := 0.0
	var widest_fov := 0.0
	var observed_wind := false
	var observed_clouds := false
	var observed_mist := false
	var paused_on_fall := false
	for frame in range(600):
		if not left_pad:
			aim(destination)
		else:
			runner.drive = 0.0
		await tick()
		if runner.global_position.y < pad.global_position.y - 3.0:
			left_pad = true
		if not runner.is_on_floor():
			airborne_frames += 1
		if checkpoint == 0 and runner.falling:
			fall_frames += 1
			depth = maxf(depth, pad.position.y - runner.position.y)
			widest_fov = maxf(widest_fov, runner.camera.fov)
			observed_wind = observed_wind or (game._wind_roar.playing and game._slipstream.playing and game._wind_roar.pitch_scale > 1.2)
			observed_clouds = observed_clouds or game.airfield._puffs.visible
			observed_mist = observed_mist or game.hud._mist > 0.3
			if not paused_on_fall and game._fall_elapsed > 0.55:
				var altitude := runner.position.y
				var pitch: float = runner.camera.rotation.x
				runner.turn_view(0.0, 0.24)
				expect(runner.camera.rotation.x > pitch + 0.20, "Skyway runner can look around in freefall")
				game._pause()
				for _i in 8:
					await tick()
				expect(runner.position.y == altitude and not game._wind_roar.playing and not game._slipstream.playing, "pausing freezes the fall and stops both wind layers")
				game.hud.resume_requested.emit()
				expect(game._wind_roar.playing and game._slipstream.playing, "continuing resumes the wind layers")
				paused_on_fall = true
		if left_pad and runner.is_on_floor() and runner.floor_index == checkpoint:
			if checkpoint == 0:
				expect(airborne_frames / 60.0 > 2.2 and fall_frames / 60.0 >= 2.60 and fall_frames / 60.0 <= 2.80, "Skyway commits to a multi-second fall before respawn")
				expect(depth > 85.0 and widest_fov > 108.0, "Skyway reaches a deep plunge with velocity-linked FOV")
				expect(observed_wind and observed_clouds and observed_mist, "Skyway layers wind loops, cloud puffs and a late mist veil")
				expect(not runner.falling and runner.fall_intensity == 0.0 and runner.camera.fov == 77.0 and runner.camera.rotation.z == 0.0 and runner.camera.h_offset == 0.0 and runner.camera.v_offset == 0.0, "Skyway respawn resets camera and fall state")
				expect(not game._wind_roar.playing and not game._slipstream.playing and not game.airfield._streaks.visible and game.hud._mist > 0.0, "Skyway respawn stops wind and reveals the post through mist")
				for _i in 32:
					await tick()
				expect(not game.hud._fall_veil.visible, "checkpoint mist clears after respawn")
			return expect(game.checkpoint == course.checkpoints.find(checkpoint), "fall recovers at checkpoint pad %d" % checkpoint)
	return expect(false, "fall recovery at checkpoint %d timed out" % checkpoint)

func check_legacy_saves() -> void:
	await open_game()
	for old_post in range(13):
		var file := ConfigFile.new()
		file.set_value("route", "post", old_post)
		expect(file.save(save_file) == OK, "write isolated legacy checkpoint %d" % old_post)
		expect(game._read_post() == old_post, "legacy checkpoint %d retains its route position" % old_post)
	await close_game()
	await open_game()
	expect(game.state == &"menu" and game.checkpoint == 12, "old completed route now opens at level 13")
	expect(game.hud._description.text.begins_with("MAIL POST 13 / 48"), "legacy continuation card reports post 13 of 48")
	game.begin_run()
	for frame in range(60):
		await tick()
	expect(runner.floor_index == course.checkpoints[12], "old completion physically continues from level 13")
	await close_game()
	DirAccess.remove_absolute(save_file)

func check_round_shape(index: int) -> void:
	var pad: PhysicsBody3D = course.pads[index]
	var radius: float = pad.get_meta("footprint").x * 0.5
	var space := runner.get_world_3d().direct_space_state
	var center := pad.global_position
	var center_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(center + Vector3.UP, center + Vector3.DOWN, 1))
	var corner := center + Vector3(radius * 0.82, 0.0, radius * 0.82)
	var corner_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(corner + Vector3.UP, corner + Vector3.DOWN, 1))
	expect(not center_hit.is_empty() and center_hit.collider == pad, "round drum has a physical center landing")
	expect(corner_hit.is_empty(), "round drum has no rectangular invisible corners")

func check_belt(index: int) -> bool:
	var pad: PhysicsBody3D = course.pads[index]
	for frame in range(120):
		var distance := flat_distance(runner.global_position, pad.global_position)
		aim(pad.global_position, 1.0 if distance > 0.35 else 0.0)
		await tick()
		if distance < 0.35:
			break
	runner.drive = 0.0
	for frame in range(15):
		await tick()
	var origin := runner.global_position
	for frame in range(15):
		await tick()
	var delta := runner.global_position - origin
	var forward := Vector3.FORWARD.rotated(Vector3.UP, float(pad.get_meta("course_yaw")))
	var speed: float = pad.get_meta("belt_speed")
	return expect(runner.floor_index == index and delta.dot(forward) * signf(speed) > 0.12, "conveyor %.2f m/s physically carries an idle runner in its marked direction" % speed)

func check_pulse(index: int) -> bool:
	var pad: PhysicsBody3D = course.pads[index]
	runner.drive = 0.0
	var absent := false
	var restored := false
	var returned := false
	for frame in range(1100):
		await tick()
		if pad.collision_layer == 0:
			absent = true
		if absent and pad.collision_layer == 1:
			restored = true
		if absent and runner.is_on_floor() and runner.floor_index == course.checkpoints[game.checkpoint]:
			returned = true
		if restored and returned:
			break
	expect(absent, "timed platform retracts and removes physical collision")
	expect(restored, "timed platform returns after its off phase")
	return expect(returned, "waiting on a retracting platform falls and returns to the saved post")
