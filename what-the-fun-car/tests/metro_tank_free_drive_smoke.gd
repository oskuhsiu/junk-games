extends SceneTree

const City = preload("res://scripts/metro_city.gd")
const Building = preload("res://scripts/breakable_building.gd")

var game: RacingGame
var city: City
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-tank-free-drive-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	game.hud.preferences_applied.emit(preferences)
	var hud := game.hud
	for index in RacingGame.VEHICLE_IDS.find("fire_engine"):
		_tap(hud._vehicle)
	_tap(hud._metro_duty_button)
	await _frames(8)
	_check(game.duty != null and hud._duty_panel.is_visible_in_tree(), "A shift is active before the vehicle change")
	_press(KEY_P)
	_tap(hud._pause_garage)
	for index in RacingGame.VEHICLE_IDS.find("parade_tank") - game.vehicle_index:
		_tap(hud._vehicle)
	_check(not hud._metro_duty_button.is_visible_in_tree() and not hud._vehicle_duty_label.visible
		and not RacingGame.METRO_JOBS.has("parade_tank"), "The tank has no assignment or duty badge in the Garage")
	_tap(hud._drive_button)
	await _frames(25)
	city = game.track as City
	if not _check(game.running and game.free_drive and city != null and game.duty == null and game._tank_weapons != null,
		"Metro City starts the tank in free drive"):
		await _finish()
		return
	_check(game.car.grounded and not hud._duty_panel.visible and city.nav_target_name.is_empty() and hud._map.nav_path.is_empty()
		and hud._work_button.is_visible_in_tree() and hud._work_button.text.begins_with("FIRE"),
		"The old assignment and GPS route disappear and the free-drive action is available")
	var street := Transform3D(Basis.IDENTITY, Vector3(122.4, 0.76, -444.0))
	game.car.reset_to(street.translated(Vector3.UP * 5.0))
	await _frames(3)
	_press(KEY_F)
	_check(not game.car.grounded and game._tank_weapons._projectiles.is_empty(), "The airborne tank cannot fire")
	game.car.reset_to(street)
	await _frames(25)
	var building := city.get_node("CityBuildings/CityBuilding_153") as Building
	_press(KEY_F)
	_check(game._tank_weapons._projectiles.size() == 1 and game._tank_weapons._muzzle_flash.visible and game.audio._cannon.playing,
		"Keyboard input starts the existing visual and audio effects")
	_press(KEY_P)
	await _frames(18)
	_check(building._cannon_hits == 0 and game._tank_weapons._projectiles.size() == 1, "Pause freezes shots in flight")
	_press(KEY_P)
	await _frames(15)
	_tap(hud._work_button)
	await _frames(15)
	_check(building._cannon_hits == 2 and building.damage_stage == 1 and building.damage_art.is_visible_in_tree(),
		"An unmarked city building visibly takes damage from keyboard and touch input")
	for shot in 18:
		_press(KEY_F)
		await _frames(10)
	await _frames(390)
	_check(building.damage_stage == 3 and building.damage_art.is_visible_in_tree() and game.running and not game.finished
		and game.duty == null and not hud._duty_panel.visible and city.nav_target_name.is_empty() and game._shift_jobs_completed == 0
		and hud._work_button.text.begins_with("FIRE"), "Destruction never starts a handover or dispatches a new job")
	_press(KEY_L)
	_check(not city.nav_target_name.is_empty(), "The tank can still choose an ordinary landmark")
	var previous := game._tank_weapons
	_press(KEY_F)
	_press(KEY_R)
	await _frames(25)
	_check(not is_instance_valid(previous) and game._tank_weapons._projectiles.is_empty() and building.damage_stage == 0
		and game.duty == null and city.nav_target_name.is_empty(), "Restart clears projectiles and damage without assigning a mission")
	_press(KEY_P)
	_tap(hud._pause_garage)
	_tap(hud._vehicle)
	_tap(hud._drive_button)
	await _frames(25)
	_check(game.running and game._tank_weapons == null and game.duty == null and not hud._work_button.visible,
		"Changing vehicles removes the tank action")
	await _finish()


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _tap(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = pressed
		event.position = button.get_global_rect().get_center()
		root.push_input(event, true)


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL " + label)
	return condition


func _finish() -> void:
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro tank free drive: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
