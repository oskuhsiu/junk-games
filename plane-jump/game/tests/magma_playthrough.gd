extends "res://tests/course_playthrough.gd"

const Rider := preload("res://runner.gd")
const Geometry := preload("res://course.gd")
const MECHANICS := [&"bounce", &"catapult", &"geyser", &"sinker", &"tilt", &"scorch", &"slide", &"crossbelt", &"spinner", &"ferry"]
const SKY_POST := 17

var departures: Dictionary = {}

func _initialize() -> void:
	save_file = OS.get_temp_dir().path_join("plane_jump_magma_playthrough_%s.cfg" % OS.get_process_id())
	call_deferred("run")

func run() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("route", "post", SKY_POST)
	expect(legacy.save(save_file) == OK, "write an isolated legacy Skyway save")
	await open_magma()
	expect(game.state == &"menu" and game.checkpoint == 0, "Magma starts at its first post with a Skyway-only save")
	check_layout()
	var mechanics: Variant = await check_mechanics()
	expect(mechanics == true, "mechanic probes completed")
	var complete: Variant = await play_magma()
	expect(complete == true, "Magma playthrough completed")
	await close_game()
	if FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(save_file)
	expect(binary_only, "Magma pilot uses only digital forward, back and release")
	expect(max_yaw_step <= Rider.KEYBOARD_YAW_SPEED / 60.0 + 0.00001, "Magma pilot turns within keyboard angular speed")
	print("MAGMA PILOT INPUT: %d binary drive updates, maximum yaw step %.5f radians; retries %s" % [drive_updates, max_yaw_step, retry_counts])
	print("MAGMA PLAYTHROUGH RESULTS: %d passed, %d failed; %d unique pad landings, %d physics ticks" % [passed, failed, landings.size(), ticks])
	quit(1 if failed > 0 else 0)

func open_magma() -> void:
	await open_game()
	expect(game.route == &"sky" and game.checkpoint == SKY_POST, "fresh scene defaults to Skyway and retains its saved post")
	game.hud._magma_button.pressed.emit()
	course = game.course
	await process_frame

func check_layout() -> void:
	var titles: Dictionary = {}
	for title: String in course.sector_titles:
		titles[title] = true
	var finishes := 0
	var steps: Array[int] = []
	var ferry_clearance := true
	var kinds: Dictionary = {}
	var headings: Dictionary = {}
	var swept_bounds: Array[Rect2] = []
	var clear_course := true
	for pad: PhysicsBody3D in course.pads:
		var kind: StringName = pad.get_meta(&"kind")
		kinds[kind] = true
		headings[pad.get_meta(&"course_yaw")] = true
		var center: Vector3 = pad.get_meta(&"rest_position", pad.position)
		var footprint: Vector2 = pad.get_meta(&"footprint")
		var half := footprint * 0.5
		if pad.has_meta(&"motion_amplitude"):
			var axis: Vector3 = pad.get_meta(&"motion_axis")
			var amplitude: float = pad.get_meta(&"motion_amplitude")
			half += Vector2(absf(axis.x), absf(axis.z)) * amplitude
			if kind == &"orbit":
				half += Vector2(absf(axis.z), absf(axis.x)) * amplitude * 0.65
		elif kind == &"tilt":
			half += Vector2.ONE * 0.20
		var bounds := Rect2(Vector2(center.x, center.z) - half, half * 2.0)
		for previous in swept_bounds:
			if bounds.intersects(previous):
				clear_course = false
				print("Overlapping swept footprint at Magma pad ", pad.get_meta(&"index"))
				break
		swept_bounds.append(bounds)
		if kind == &"finish":
			finishes += 1
		if kind == &"ferry":
			var origin: Vector3 = pad.get_meta(&"rest_position")
			var axis: Vector3 = pad.get_meta(&"motion_axis")
			var amplitude: float = pad.get_meta(&"motion_amplitude")
			var depth: float = pad_extent(pad, axis, 0.0)
			var index: int = pad.get_meta(&"index")
			var previous: PhysicsBody3D = course.pads[index - 1]
			var next: PhysicsBody3D = course.pads[index + 1]
			var previous_gap := (origin - previous.position).dot(axis) - depth - pad_extent(previous, axis, 0.0)
			var next_gap := (next.position - origin).dot(axis) - depth - pad_extent(next, axis, 0.0)
			ferry_clearance = ferry_clearance and minf(previous_gap, next_gap) - amplitude > 1.2 and maxf(previous_gap, next_gap) - amplitude < 2.4
	for sector in course.checkpoints.size():
		var end: int = course.checkpoints[sector + 1] if sector + 1 < course.checkpoints.size() else course.pads.size() - 1
		steps.append(end - course.checkpoints[sector] - 1)
	expect(course.checkpoints.size() == 48 and titles.size() == 48, "Magma has 48 posts and 48 distinct sector names")
	expect(finishes == 1 and course.pads[-1].get_meta(&"kind") == &"finish", "Magma ends at one Obsidian Beacon pad")
	expect(steps.min() >= 16 and steps.max() <= 24 and course.pads.size() >= 900, "Magma has %d pads and %d–%d steps per sector" % [course.pads.size(), steps.min(), steps.max()])
	expect(headings.size() == 3 and headings.has(0.0) and headings.has(-PI / 2.0) and headings.has(PI / 2.0), "Magma course headings stay on forward and lateral axes")
	expect(clear_course, "Magma pad footprints remain separated throughout their motion")
	expect(ferry_clearance, "ferry rails keep a clean, jumpable gap at both ends of the route")
	for kind in MECHANICS:
		expect(kinds.has(kind), "authored course includes %s" % kind)

func fixture(kind: StringName, offset := Vector3.ZERO, height := 0.20) -> int:
	game.begin_run()
	for pad: PhysicsBody3D in course.pads:
		if pad.get_meta(&"kind") != kind:
			continue
		course.focus_sector(pad.get_meta(&"sector"))
		var yaw: float = pad.get_meta(&"course_yaw")
		runner.relocate(pad.position + offset.rotated(Vector3.UP, yaw) + Vector3.UP * height, yaw)
		return pad.get_meta(&"index")
	return -1

func wait_for_pad(index: int, frames := 75) -> bool:
	for _i in frames:
		await tick()
		if runner.floor_index == index and runner.is_on_floor():
			return true
	return false

func check_mechanics() -> bool:
	var index := fixture(&"bounce")
	if not expect(await wait_for_pad(index), "trampoline touched by collision"):
		return false
	expect(is_equal_approx(runner.velocity.y, Rider.BOUNCE_SPEED), "trampoline auto-launches at 12.8 m/s with no input")
	index = fixture(&"bounce", Vector3.ZERO, 0.65)
	for _i in 30:
		await tick()
		if runner.position.y - course.pads[index].position.y < 0.20:
			runner.press_jump()
			break
	if not expect(await wait_for_pad(index), "buffered trampoline touched by collision"):
		return false
	expect(runner.velocity.y > Rider.BOUNCE_SPEED + 0.4, "buffered jump adds lift to trampoline")

	index = fixture(&"catapult")
	if not expect(await wait_for_pad(index), "catapult touched by collision"):
		return false
	var launch_pad: PhysicsBody3D = course.pads[index]
	var heading := Vector3.FORWARD.rotated(Vector3.UP, float(launch_pad.get_meta(&"heading")))
	var horizontal := Vector3(runner.velocity.x, 0.0, runner.velocity.z)
	expect(is_equal_approx(runner.velocity.y, Rider.CATAPULT_UP_SPEED) and is_equal_approx(horizontal.dot(heading), Rider.CATAPULT_SPEED), "catapult launches up at 10.6 m/s and forward at 13.8 m/s")
	for _i in 12:
		await tick()
	horizontal = Vector3(runner.velocity.x, 0.0, runner.velocity.z)
	expect(not runner.is_on_floor() and horizontal.dot(heading) > 12.8, "catapult retains its forward launch momentum in the air")
	for _i in 11:
		aim(runner.position + heading.rotated(Vector3.UP, 0.63) * 5.0)
		await tick()
	horizontal = Vector3(runner.velocity.x, 0.0, runner.velocity.z)
	expect(horizontal.normalized().dot(heading) < 0.994 and horizontal.length() > Rider.RUN_SPEED, "catapult retains mid-air steering at boosted speed")

	index = fixture(&"geyser")
	if not expect(await wait_for_pad(index), "runner stands on the dormant geyser"):
		return false
	var vent: PhysicsBody3D = course.pads[index]
	var warning := false
	var eruption := false
	for _i in 450:
		await tick()
		var phase: float = course.fixture_phase(vent)
		warning = warning or (phase >= Geometry.GEYSER_WARNING and phase < Geometry.GEYSER_ERUPTION and runner.floor_index == index)
		if runner.velocity.y > 12.9 and not runner.is_on_floor():
			eruption = phase >= Geometry.GEYSER_ERUPTION
			break
	expect(warning and eruption, "geyser warns, erupts and lifts a standing runner at 13.4 m/s")
	index = fixture(&"geyser")
	var approach: PhysicsBody3D = course.pads[index - 1]
	runner.relocate(approach.position + Vector3.UP * 0.1, approach.get_meta(&"heading"))
	for _i in 450:
		await tick()
		var phase: float = course.fixture_phase(vent)
		if phase >= Geometry.GEYSER_ERUPTION and phase < 0.92:
			break
	runner.relocate(vent.position + Vector3.UP * 2.3, vent.get_meta(&"heading"))
	await tick()
	expect(runner.velocity.y > 12.9 and not runner.is_on_floor(), "active geyser catches a runner passing above the vent")

	index = fixture(&"sinker", Vector3(0.0, 0.0, 0.65))
	if not expect(await wait_for_pad(index), "runner boards the sinking raft"):
		return false
	var raft: PhysicsBody3D = course.pads[index]
	var rest: Vector3 = raft.get_meta(&"rest_position")
	for _i in 24:
		await tick()
	expect(is_equal_approx((rest.y - raft.position.y) / 0.4, 1.9) and runner.floor_index == index and absf(runner.position.y - raft.position.y) < 0.12, "sinker carries the runner downward at 1.9 m/s")
	expect(await cross_magma(index + 1), "runner safely jumps off the sinking raft")
	for _i in 45:
		await tick()
	expect(is_equal_approx(raft.position.y, rest.y), "empty raft floats back to its original height")
	index = fixture(&"sinker")
	if not await wait_for_pad(index):
		return false
	expect(await wait_for_hazard(&"sinker", 155), "lingering on a raft to 4.5 m below rest triggers a reset")
	expect(await wait_for_pad(0) and is_equal_approx(raft.position.y, rest.y), "sinker and runner restore at the saved Magma post")

	index = fixture(&"tilt", Vector3(0.93, 0.0, 0.58))
	if not await wait_for_pad(index):
		return false
	var seesaw: PhysicsBody3D = course.pads[index]
	var tilt_start := runner.position
	var tilted := 0.0
	for _i in 25:
		await tick()
		tilted = maxf(tilted, seesaw.basis.y.angle_to(Vector3.UP))
	expect(tilted > deg_to_rad(5.0) and tilted <= Geometry.TILT_LIMIT + 0.004 and runner.floor_index == index and flat_distance(tilt_start, runner.position) > 0.10, "seesaw leans under weight, slides downhill and stays walkable")
	runner.press_jump()
	for _i in 25:
		await tick()
	expect(seesaw.basis.y.angle_to(Vector3.UP) < tilted * 0.3, "empty seesaw springs toward level")

	index = fixture(&"scorch")
	if not await wait_for_pad(index):
		return false
	var grate: PhysicsBody3D = course.pads[index]
	for _i in 32:
		await tick()
	var heat: float = grate.get_meta(&"heat")
	expect(heat > 0.42 and heat < 0.54, "forge grate heats over 1.15 seconds")
	runner.press_jump()
	for _i in 24:
		await tick()
	expect(not runner.falling and not runner.is_on_floor() and float(grate.get_meta(&"heat")) < 0.05, "jumping clear cools the grate and avoids the hazard")
	index = fixture(&"scorch")
	if not await wait_for_pad(index):
		return false
	expect(await wait_for_hazard(&"scorch", 73) and is_equal_approx(float(grate.get_meta(&"heat")), 1.0), "white-hot grate causes overheat recoil")
	expect(await wait_for_pad(0) and float(grate.get_meta(&"heat")) == 0.0, "overheat returns the runner to the saved post and clears heat")

	index = fixture(&"slide", Vector3(0.0, 0.0, 3.37))
	if not await wait_for_pad(index):
		return false
	runner.drive = 1.0
	for _i in 28:
		await tick()
	var early_speed := Vector2(runner.velocity.x, runner.velocity.z).length()
	expect(early_speed > 3.30 and early_speed < 3.65, "fireglass accelerates at low traction")
	for _i in 49:
		await tick()
	expect(runner.floor_index == index and Vector2(runner.velocity.x, runner.velocity.z).length() > 9.5, "fireglass glides at 9.6 m/s")
	runner.press_jump()
	for _i in 9:
		await tick()
	expect(not runner.is_on_floor() and Vector2(runner.velocity.x, runner.velocity.z).length() > 9.5, "fireglass keeps its speed into the leap")

	index = fixture(&"crossbelt")
	if not await wait_for_pad(index):
		return false
	var belt: PhysicsBody3D = course.pads[index]
	var across := Vector3.RIGHT.rotated(Vector3.UP, float(belt.get_meta(&"course_yaw")))
	var starting := runner.position
	for _i in 25:
		await tick()
	expect(runner.floor_index == index and (runner.position - starting).dot(across) * signf(belt.get_meta(&"belt_speed")) > 0.55, "crossbelt carries an idle runner sideways")

	index = fixture(&"spinner", Vector3(0.0, 0.0, 2.69))
	if not await wait_for_pad(index):
		return false
	expect(await vault_sweeper(course.pads[index]), "jumping clears the live sweeper to the far lip")
	index = fixture(&"spinner")
	var sweeper: PhysicsBody3D = course.pads[index]
	var side := Vector3.BACK.rotated(Vector3.UP, course.spinner_heading(sweeper)) * 1.20
	runner.relocate(sweeper.position + side + Vector3.UP * 0.18, sweeper.get_meta(&"heading"))
	if not await wait_for_pad(index):
		return false
	expect(await wait_for_hazard(&"spinner", 165), "live sweeper hits the lower body of a runner who stays grounded")
	expect(await wait_for_pad(0), "sweeper strike returns to the saved Magma post")

	index = fixture(&"ferry")
	if not await wait_for_pad(index):
		return false
	var ferry: PhysicsBody3D = course.pads[index]
	var forward: Vector3 = ferry.get_meta(&"motion_axis")
	var ferry_start := ferry.position
	var rider_start := runner.position
	for _i in 64:
		await tick()
	var traveled := ferry.position - ferry_start
	expect(traveled.dot(forward) > 0.55 and (traveled - (runner.position - rider_start)).length() < 0.18 and runner.floor_index == index, "rail barge carries the standing runner along the route")
	return await check_magma_fall()

func wait_for_hazard(kind: StringName, frames: int) -> bool:
	for _i in frames:
		await tick()
		if runner.falling:
			return game._fall_reason == kind and game._heat_roar.playing
	return false

func check_magma_fall() -> bool:
	game.begin_run()
	if not await wait_for_pad(0):
		return false
	var deck := runner.position.y
	var dive := 0.0
	var widest := 0.0
	var frames := 0
	var embers := false
	var mist := false
	for _i in 450:
		aim(Vector3(50.0, 0.0, 0.0), 0.0 if runner.falling else 1.0)
		await tick()
		if runner.falling:
			frames += 1
			dive = maxf(dive, deck - runner.position.y)
			widest = maxf(widest, runner.camera.fov)
			embers = embers or (game.airfield._streaks.visible and game._heat_roar.playing)
			mist = mist or game.hud._mist > 0.3
		elif frames > 0 and runner.floor_index == 0:
			break
	expect(frames >= 66 and frames <= 78 and dive >= 18.0 and dive <= 23.0, "Magma plunge takes %.2fs and approaches the lava %.1fm below" % [frames / 60.0, dive])
	expect(widest > 93.0 and widest <= 96.0 and embers and mist, "Magma plunge stretches FOV with rising embers, heat roar and a respawn flash")
	return expect(not runner.falling and runner.floor_index == 0 and not game._heat_roar.playing and runner.camera.fov == Rider.BASE_FOV, "Magma respawn resets the heat, camera and checkpoint")

func play_magma() -> bool:
	game.begin_run()
	if not expect(await wait_for_pad(0), "Magma begins on a real collision at post 01"):
		return false
	landings[0] = true
	var index := 1
	var reloaded := false
	while index < course.pads.size():
		if not await cross_magma(index):
			retry_counts[index] = int(retry_counts.get(index, 0)) + 1
			if retry_counts[index] > 2:
				return expect(false, "transition %d exhausted two checkpoint retries" % index)
			var post: int = course.checkpoints[game.checkpoint]
			if not await recover_from_fall():
				return false
			for _i in 27 * int(retry_counts[index]):
				await tick()
			index = post + 1
			continue
		if not expect(runner.floor_index == index and runner.is_on_floor(), "Magma pad %d reached by real collision" % index):
			return false
		landings[index] = true
		departures[course.pads[index - 1].get_meta(&"kind")] = true
		if index in course.checkpoints and game.checkpoint == 24 and not reloaded:
			await close_game()
			await open_magma()
			expect(game.checkpoint == 24 and game.state == &"menu", "Magma reloads the post reached halfway through the course")
			game.hud.play_requested.emit()
			if not expect(await wait_for_pad(index), "Magma continues by collision at the saved halfway post"):
				return false
			reloaded = true
		index += 1
	for kind in MECHANICS:
		expect(departures.has(kind), "safely crossed an authored %s platform" % kind)
	expect(landings.size() == course.pads.size() and reloaded, "every Magma pad reached in course order")
	expect(game.state == &"finish" and game.hud._instruction.text == "48 / 48  MAGMA POSTS", "Magma finish reports all 48 posts")
	check_saved(48)
	game.hud._sky_button.pressed.emit()
	expect(game.route == &"sky" and game.checkpoint == SKY_POST and game.state == &"menu", "finish selector returns to the saved Skyway preview")
	game.hud._magma_button.pressed.emit()
	course = game.course
	expect(game.state == &"finish" and flat_distance(runner.position, course.pads[-1].position) < 0.1, "completed Magma preview returns to the Obsidian Beacon")
	await close_game()
	await open_magma()
	expect(game.state == &"finish", "Magma completion persists across a scene reload")
	game.hud.replay_requested.emit()
	expect(await wait_for_pad(0) and game.state == &"run", "Magma replay returns to the first physical post")
	check_saved(0)
	await close_game()
	await open_magma()
	return expect(game.state == &"menu" and game.checkpoint == 0, "Magma replay persists without changing the Skyway save")

func check_saved(magma_post: int) -> void:
	var file := ConfigFile.new()
	expect(file.load(save_file) == OK and file.get_value("route", "post", -1) == SKY_POST and file.get_value("magma", "post", -1) == magma_post, "save stores Magma post %d alongside the original Skyway post" % magma_post)

func cross_magma(index: int) -> bool:
	var source: PhysicsBody3D = course.pads[index - 1]
	var target: PhysicsBody3D = course.pads[index]
	var from_kind: StringName = source.get_meta(&"kind")
	var to_kind: StringName = target.get_meta(&"kind")
	if from_kind == &"spinner" and not await vault_sweeper(source):
		return false
	var jumped := from_kind in [&"bounce", &"catapult"]
	var airborne := false
	var air_drive := 1.0
	var input_hold := 0
	for _frame in 690:
		if runner.floor_index == index and runner.is_on_floor():
			runner.drive = 0.0
			return true
		if runner.falling or (jumped and airborne and runner.is_on_floor() and runner.floor_index != index - 1):
			break
		if from_kind == &"geyser" and runner.velocity.y > 10.0:
			jumped = true
		var delta := target.position - source.position
		delta.y = 0.0
		var direction := delta.normalized()
		var takeoff := source.position + direction * pad_extent(source, direction, 0.31)
		var landing_margin := 0.16 if to_kind == &"spinner" else 0.72
		var landing := target.position - direction * pad_extent(target, direction, landing_margin)
		if not jumped:
			var ready := true
			if to_kind == &"pulse":
				var phase: float = course.pulse_phase(target, 0.88)
				ready = phase > 0.04 and phase < 0.55 and target.collision_layer == 1
			elif to_kind == &"geyser":
				var phase: float = course.fixture_phase(target, 0.83)
				ready = phase > 0.03 and phase < 0.59
			elif to_kind == &"ferry":
				var axis: Vector3 = target.get_meta(&"motion_axis")
				var rest: Vector3 = target.get_meta(&"rest_position")
				var arrival: Vector3 = course.moving_position(target, 0.86)
				ready = (arrival - rest).dot(axis) < -0.63
			elif from_kind == &"ferry":
				var axis: Vector3 = source.get_meta(&"motion_axis")
				var rest: Vector3 = source.get_meta(&"rest_position")
				ready = (source.position - rest).dot(axis) > 0.62
			if not ready:
				takeoff = source.position
			if from_kind == &"geyser":
				takeoff = source.position + direction * 1.13
			var approach := flat_distance(runner.position, takeoff)
			var steering := takeoff if approach > 0.85 or not ready or from_kind == &"geyser" else landing
			var hold_for_vent := from_kind == &"geyser" and (takeoff - runner.position).dot(direction) < 0.60
			if hold_for_vent:
				steering = landing
			var toward := steering - runner.position
			var yaw := atan2(-toward.x, -toward.z)
			var aligned := absf(wrapf(yaw - runner.rotation.y, -PI, PI)) < 0.15
			var drive := 1.0 if aligned and approach > 0.25 and not hold_for_vent else 0.0
			if not ready and from_kind == &"belt":
				var belt_forward := Vector3.FORWARD.rotated(Vector3.UP, float(source.get_meta(&"course_yaw")))
				steering = runner.position + belt_forward * 2.0
				var drift := (source.position - runner.position).dot(belt_forward)
				drive = signf(drift) if absf(drift) > 0.18 else 0.0
			aim(steering, drive)
			var lift: float = runner.takeoff_speed
			var flight := (lift + sqrt(maxf(0.0, lift * lift + 2.0 * Rider.GRAVITY * (runner.position.y - target.position.y)))) / Rider.GRAVITY
			var landing_distance := flat_distance(runner.position, landing)
			var landing_yaw := atan2(runner.position.x - landing.x, runner.position.z - landing.z)
			var launch_aligned := absf(wrapf(landing_yaw - runner.rotation.y, -PI, PI)) < 0.21
			var run_speed := Rider.GLIDE_SPEED if from_kind == &"slide" else Rider.RUN_SPEED
			var ready_to_jump := approach < 0.42 or (approach < 1.45 and landing_distance < run_speed * flight - 0.85)
			if ready and launch_aligned and ready_to_jump and runner.floor_index == index - 1 and from_kind != &"geyser":
				runner.drive = 1.0
				runner.press_jump()
				jumped = true
		else:
			var height := runner.position.y - target.position.y
			var discriminant := runner.velocity.y * runner.velocity.y + 2.0 * Rider.GRAVITY * height
			var remaining := (runner.velocity.y + sqrt(maxf(0.0, discriminant))) / Rider.GRAVITY
			if target.has_meta(&"motion_period"):
				var predicted: Vector3 = course.moving_position(target, maxf(0.0, remaining))
				landing += predicted - target.position
			if input_hold <= 0:
				var needed := flat_distance(runner.position, landing) / maxf(0.08, remaining)
				var heading := landing - runner.position
				heading.y = 0.0
				var projected := Vector3(runner.velocity.x, 0.0, runner.velocity.z).dot(heading.normalized())
				air_drive = 1.0 if needed > projected - 0.25 and flat_distance(runner.position, landing) > 0.16 else 0.0
				input_hold = 4
			aim(landing, air_drive)
			input_hold -= 1
		if not runner.is_on_floor():
			airborne = true
		await tick()
		if runner.position.y < minf(source.position.y, target.position.y) - 4.2:
			break
		if jumped and airborne and runner.floor_index == index - 1 and runner.is_on_floor() and from_kind not in [&"bounce", &"catapult", &"geyser"]:
			break
	runner.drive = 0.0
	print("MISSED %d %s → %d %s at %s, floor %d, velocity %s, source %s, target %s, hazard %s" % [index - 1, from_kind, index, to_kind, runner.position, runner.floor_index, runner.velocity, source.position, target.position, game._fall_reason if runner.falling else &""])
	return false

func vault_sweeper(pad: PhysicsBody3D) -> bool:
	var yaw: float = pad.get_meta(&"course_yaw")
	var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var depth := pad_extent(pad, forward, 0.0)
	var index: int = pad.get_meta(&"index")
	if (runner.position - pad.position).dot(forward) > 0.9:
		return true
	var destination := pad.position + forward * (depth - 0.34)
	var jumped := false
	var airborne := false
	for _i in 240:
		if runner.falling:
			break
		if jumped and airborne and runner.floor_index == index and runner.is_on_floor():
			runner.drive = 0.0
			return (runner.position - pad.position).dot(forward) > 1.85
		var toward := destination - runner.position
		var facing := atan2(-toward.x, -toward.z)
		var aligned := absf(wrapf(facing - runner.rotation.y, -PI, PI)) < 0.14
		var angle: float = course.spinner_heading(pad) + TAU * 0.38 / float(pad.get_meta(&"period")) - yaw
		var ready := absf(sin(angle)) < 0.32
		var speed := maxf(0.0, runner.velocity.dot(forward))
		var braking_distance := speed * speed / 66.0
		var distance := toward.dot(forward)
		var drive := 1.0 if jumped and distance > braking_distance + 0.05 else 0.0
		aim(destination if distance > 0.13 else runner.position + forward * 2.0, drive)
		if not jumped and aligned and ready and runner.is_on_floor():
			runner.drive = 1.0
			runner.press_jump()
			jumped = true
		airborne = airborne or not runner.is_on_floor()
		await tick()
	runner.drive = 0.0
	print("MISSED sweeper vault %d at %s relative to %s, floor %d, jumped %s, hazard %s" % [index, runner.position, pad.position, runner.floor_index, jumped, game._fall_reason if runner.falling else &""])
	return false
