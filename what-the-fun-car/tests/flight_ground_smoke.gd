extends SceneTree

const FLIGHT = preload("res://scripts/airplane_flight.gd")
const AIRCRAFT := "airfield_plane"
const FRAMES := 10
const CAMERA_STEP := Vector3(0.11, 0.0, 0.14)
const SOUTH_MEADOW := Rect2i(-170, -255, 24, 18)
const NORTH_MEADOW := Rect2i(-133, -399, 44, 22)
const WEST_MEADOW := Rect2i(-386, -98, 36, 36)
const RUNWAY := Rect2i(-155, -351, 48, 10)
const OPEN_WATER := Rect2i(-400, -1630, 240, 160)

enum Surface { OTHER, GRASS, SAND, ASPHALT, WATER }

var game: RacingGame
var pictures := ""
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Flight ground smoke needs a rendering window")
		quit(1)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--pictures="):
			pictures = arg.trim_prefix("--pictures=")
	if not pictures.is_empty() and DirAccess.make_dir_recursive_absolute(pictures) != OK:
		printerr("Cannot create picture directory " + pictures)
		quit(1)
		return
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	var record_path := OS.get_temp_dir().path_join("flight-ground-smoke-%d.cfg" % OS.get_process_id())
	game.record_path = record_path
	root.gui_disable_input = true
	root.add_child(game)
	await process_frame
	var aircraft := RacingGame.VEHICLE_IDS.find(AIRCRAFT)
	for index in posmod(aircraft - game.vehicle_index, RacingGame.VEHICLE_IDS.size()):
		game.hud.vehicle_requested.emit()
	var flight := _launch("VehicleFlight")
	if flight != null:
		var launch := flight.plane.global_position
		var launch_camera := flight.camera.global_transform
		var high_camera := Transform3D(launch_camera.basis, Vector3(-32, 190, 365))
		await _check_ground(flight, "launch", launch, launch_camera, [SOUTH_MEADOW], [Surface.GRASS])
		await _check_ground(flight, "high", launch + high_camera.origin - launch_camera.origin, high_camera, [NORTH_MEADOW, WEST_MEADOW, RUNWAY, OPEN_WATER], [Surface.GRASS, Surface.GRASS, Surface.ASPHALT, Surface.WATER])
		game.hud.flight_garage_requested.emit()
		await process_frame
		var pigeon := _launch("Pigeon")
		if pigeon != null:
			await _check_bird(pigeon)
			game.hud.flight_garage_requested.emit()
			await process_frame
	game.queue_free()
	await process_frame
	await process_frame
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)
	print("Flight ground: %d failures" % failures)
	quit(int(failures > 0))


func _launch(choice: String) -> FLIGHT:
	if not _check(game.hud._fly_button.is_visible_in_tree(), "Garage offers Fly"):
		return null
	game.hud._fly_button.pressed.emit()
	var button := game.hud.find_child(choice, true, false) as Button
	if not _check(button != null and button.is_visible_in_tree(), "Fly offers " + choice):
		return null
	button.pressed.emit()
	var flight := game.flight
	if not _check(flight != null and flight.camera.is_current(), choice + " enters Port Alder flight"):
		return null
	flight.set_physics_process(false)
	return flight


func _check_ground(flight: FLIGHT, name: String, position: Vector3, camera_pose: Transform3D, patches: Array[Rect2i], expected: Array[int]) -> void:
	var earlier: Array[PackedByteArray] = []
	var covered: Array[int] = []
	var wrong_layer: Array[int] = []
	var switches: Array[int] = []
	for patch_index in patches.size():
		earlier.append(PackedByteArray())
		covered.append(0)
		wrong_layer.append(0)
		switches.append(0)
	for frame in FRAMES:
		flight.plane.global_position = position + CAMERA_STEP * frame
		flight._chase_camera(false)
		flight.camera.global_transform = camera_pose.translated(CAMERA_STEP * frame)
		var image := await _capture("%s-%02d" % [name, frame])
		for patch in patches.size():
			var observed := _sample(image, flight.camera, patches[patch], expected[patch])
			for index in observed.size():
				var current := observed[index]
				if current == expected[patch]:
					covered[patch] += 1
				elif current == Surface.SAND or current == Surface.GRASS:
					wrong_layer[patch] += 1
				if frame > 0:
					var previous := earlier[patch][index]
					if previous != current and previous != Surface.OTHER and current != Surface.OTHER and (previous == expected[patch] or current == expected[patch]):
						switches[patch] += 1
			earlier[patch] = observed
	for patch in patches.size():
		var total := earlier[patch].size() * FRAMES
		var label: String = Surface.keys()[expected[patch]]
		var report := "%s %s at %s: %d/%d expected pixels, %d grass or sand intrusions, %d adjacent surface switches" % [name, label, patches[patch].get_center(), covered[patch], total, wrong_layer[patch], switches[patch]]
		_check(covered[patch] >= total * 0.97 and wrong_layer[patch] <= total * 0.01 and switches[patch] <= total * 0.01, report)


func _sample(image: Image, camera: Camera3D, patch: Rect2i, expected: Surface) -> PackedByteArray:
	var image_scale := Vector2(image.get_size()) / root.get_visible_rect().size
	var image_bounds := Rect2i(Vector2i.ZERO, image.get_size())
	var stride := 2 if expected != Surface.WATER else 24
	var height := -0.032 if expected == Surface.GRASS else 0.009
	if expected == Surface.WATER:
		height = -2.9
	var samples := PackedByteArray()
	for z in range(patch.position.y, patch.end.y, stride):
		for x in range(patch.position.x, patch.end.x, stride):
			var point := Vector3(x, height, z)
			var pixel := Vector2i(camera.unproject_position(point) * image_scale)
			samples.append(_surface(image.get_pixelv(pixel), expected) if image_bounds.has_point(pixel) else Surface.OTHER)
	return samples


func _surface(color: Color, expected: Surface) -> Surface:
	var r := color.r8
	var g := color.g8
	var b := color.b8
	if g - r >= 5 and g >= 140 and g - b >= 12:
		return Surface.GRASS
	if r - g >= 2 and g >= 150 and g - b >= 19:
		return Surface.SAND
	if g - r >= 9 and b - r >= 8 and g <= 178:
		return Surface.WATER if expected == Surface.WATER and b >= g else Surface.ASPHALT
	return Surface.OTHER


func _check_bird(flight: FLIGHT) -> void:
	await _capture("pigeon")
	var view := flight.camera.global_transform.affine_inverse()
	var closest := INF
	for part: MeshInstance3D in flight.bird.find_children("*", "MeshInstance3D", true, false):
		var box := part.get_aabb()
		for corner in 8:
			closest = minf(closest, -(view * part.to_global(box.get_endpoint(corner))).z)
	_check(is_finite(closest) and closest > flight.camera.near, "Pigeon model clears near plane at launch (mesh %.3f m, near %.3f m)" % [closest, flight.camera.near])


func _capture(name: String) -> Image:
	await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	if not pictures.is_empty():
		_check(image.save_png(pictures.path_join(name + ".png")) == OK, "Captured " + name)
	return image


func _check(ok: bool, message: String) -> bool:
	if ok:
		print("PASS ", message)
	else:
		printerr("FAIL ", message)
		failures += 1
	return ok
