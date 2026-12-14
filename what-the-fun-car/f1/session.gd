extends Node3D

signal garage_requested

const Circuit = preload("res://f1/track.gd")
const Car = preload("res://f1/car.gd")
const Visual = preload("res://f1/visual.gd")
const Controls = preload("res://f1/input.gd")
const Records = preload("res://f1/records.gd")
const Timing = preload("res://f1/timing.gd")
const Hud = preload("res://f1/hud.gd")

var starting_tyres := Car.Tyre.new("medium", 90.0, 0.0)
var preferences := DrivingPreferences.new()
var controls := Controls.new()
var cars: Array[Car] = []
var views: Array[Visual] = []
var track := Circuit.new()
var hud := Hud.new()
var elapsed := 0.0
var paused := false
var _rescue_requested := false
var world := Node3D.new()
var record := ConfigFile.new()
var save_record := _save_standalone
var records: Records
var timers: Array[Timing] = []
var screen := "drive"
var split := ""


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if save_record == _save_standalone and FileAccess.file_exists("user://circuit_record.cfg"):
		var error := record.load("user://circuit_record.cfg")
		assert(error == OK)
	world.process_mode = PROCESS_MODE_PAUSABLE
	add_child(world)
	if get_viewport().world_3d.environment == null:
		var sky := WorldEnvironment.new()
		sky.environment = Environment.new()
		sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		sky.environment.ambient_light_color = Color("a7b7d9")
		sky.environment.ambient_light_energy = 0.72
		world.add_child(sky)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-1, -0.6, 0)
		world.add_child(sun)
	world.add_child(track)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	hud.controls = controls
	layer.add_child(hud)
	hud.button(hud.actions, Hud.local("VIEW", "視角"), change_view)
	hud.button(hud.actions, Hud.local("RESET", "救援"), request_rescue)
	hud.button(hud.actions, Hud.local("PAUSE", "暫停"), set_paused.bind(true), true)
	Input.joy_connection_changed.connect(controls.gamepad_connection_changed)
	restart()


func _save_standalone() -> void:
	var error := record.save("user://circuit_record.cfg")
	if error != OK:
		push_error(error_string(error))


func _exit_tree() -> void:
	Input.joy_connection_changed.disconnect(controls.gamepad_connection_changed)
	if paused:
		get_tree().paused = false


func restart() -> void:
	set_paused(false)
	elapsed = 0.0
	if not views.is_empty():
		views[0].mirror.queue_free()
		for car in cars:
			world.remove_child(car)
			car.queue_free()
	timers.clear()
	split = ""
	records = Records.new(record, save_record, controls.automatic)
	cars.clear()
	views.clear()
	_spawn(0)
	views[0].add_mirror(hud)
	views[0].mirror.move_to_front()
	hud.modal.move_to_front()
	hud.update_car(cars[0], controls.automatic)


func _spawn(id: int) -> void:
	var car := Car.new()
	car.track = track
	car.fit_tyres(starting_tyres.compound, starting_tyres.temperature, starting_tyres.wear)
	world.add_child(car)
	car.reset_at(track.grid(id), -10.0 - id * 8.0)
	cars.append(car)
	var view := Visual.new(id, preferences)
	car.add_child(view)
	views.append(view)
	view.sync(0)
	var timer := Timing.new(id, track, false)
	timer.reset_sample(car.nose(), car.distance + Car.NOSE, elapsed)
	timers.append(timer)


func request_rescue() -> void:
	_rescue_requested = true


func rescue(id := 0) -> void:
	var car := cars[id]
	var at := car.distance
	car.reset_at(track.sample_transform(at), at)
	views[id].sync(0)
	timers[id].reset_sample(car.nose(), at + Car.NOSE, elapsed)
	split = ""
	if id == 0:
		controls.clear()


func change_view() -> void:
	views[0].set_chase(not views[0].chase)
	views[0].sync(0)


func set_paused(value: bool) -> void:
	screen = "pause" if value else "drive"
	paused = value
	get_tree().paused = value
	controls.clear()
	_rescue_requested = false
	if not paused:
		hud.modal.hide()
		return
	hud.panel(Hud.local("PAUSED", "暫停"))
	hud.button(hud.menu, Hud.local("RESUME", "繼續"), set_paused.bind(false), true).grab_focus()
	hud.button(hud.menu, Hud.local("CALIBRATE", "校正"), calibrate)
	hud.button(hud.menu, Hud.local("AUTO", "自動換檔") if controls.automatic else Hud.local("MANUAL", "手排"), toggle_gears)
	hud.button(hud.menu, Hud.local("DEADZONE", "死區") + "   %d°" % roundi(rad_to_deg(controls.steering_deadzone)), toggle_deadzone)
	hud.button(hud.menu, Hud.local("END PRACTICE", "結束練習"), summary)
	hud.button(hud.menu, Hud.local("RESTART", "重新開始"), restart)
	hud.button(hud.menu, Hud.local("GARAGE", "回車庫"), leave)


func toggle_gears() -> void:
	controls.automatic = not controls.automatic
	records = Records.new(record, save_record, controls.automatic)
	if timers[0].lap_start >= 0:
		timers[0].valid = false
	split = ""
	set_paused(true)


func toggle_deadzone() -> void:
	controls.steering_deadzone = deg_to_rad(1.0) if controls.steering_deadzone == 0 else 0.0
	set_paused(true)


func calibrate() -> void:
	controls.sample_gravity(Input.get_gravity(), OS.has_feature("ios"))
	controls.calibrate()


func leave() -> void:
	set_paused(false)
	if garage_requested.get_connections().is_empty():
		get_tree().quit()
	else:
		garage_requested.emit()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_node_ready() and not paused:
		set_paused(true)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and hud.touch(event):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_P:
				if screen in ["menu", "summary"]:
					leave()
					return
				set_paused(not paused)
			KEY_T: calibrate()
			KEY_C:
				if not paused:
					change_view()
			KEY_BACKSPACE:
				if not paused:
					request_rescue()
	if not paused:
		controls.handle(event)


func selection() -> void:
	set_paused(true)
	screen = "menu"
	hud.panel("F1   /   ATLAS CIRCUIT")
	hud.button(hud.menu, Hud.local("SOLO PRACTICE", "單車自開"), restart, true).grab_focus()
	hud.button(hud.menu, Hud.local("GARAGE", "回車庫"), leave)


func summary(page := 0) -> void:
	screen = "summary"
	var laps := timers[0].laps
	var title := Hud.local("PRACTICE", "練習") + "    /    %d" % laps.size()
	for i in range(page * 5, mini(laps.size(), (page + 1) * 5)):
		var lap := laps[i]
		title += "\n%02d    %s    %s" % [i + 1, clock(lap.time), "" if lap.valid else Hud.local("INVALID", "無效")]
	hud.panel(title)
	if laps.size() > 5:
		hud.button(hud.menu, Hud.local("MORE", "下一頁"), summary.bind((page + 1) % ceili(laps.size() / 5.0)))
	hud.button(hud.menu, Hud.local("RETRY", "再試一次"), restart, true).grab_focus()
	hud.button(hud.menu, Hud.local("GARAGE", "回車庫"), leave)


static func clock(seconds: float) -> String:
	if seconds <= 0 or not is_finite(seconds):
		return "—"
	var ms := roundi(seconds * 1000)
	return "%d:%02d.%03d" % [floori(ms / 60000.0), floori(ms / 1000.0) % 60, ms % 1000]


func _time_car(id: int) -> Dictionary:
	var car := cars[id]
	var contacts := PackedFloat32Array()
	for wheel in car.wheels:
		contacts.append(track.surface(wheel.contact, car.distance).lateral)
	var nose := car.nose()
	return timers[id].update(nose, track.surface(nose, car.distance).distance, contacts, elapsed)


func _practice() -> void:
	var timer := timers[0]
	var completed := timer.laps.size()
	var state := _time_car(0)
	for event: Dictionary in state.events:
		var reference := records.sectors()
		var sector: int = track.gates[event.gate].sector
		if sector > 0:
			split = "S%d" % sector
			if not reference.is_empty():
				split += "   %+.3f" % (timer.sectors[sector - 1] - reference[sector - 1])
		elif event.gate == 0:
			split = ""
			if timer.laps.size() == completed:
				continue
			var lap: Dictionary = timer.laps.back()
			if not reference.is_empty():
				split = "S3   %+.3f" % (lap.sectors[2] - reference[2])
			records.record_practice(lap)
	var last := clock(timer.laps.back().time) if not timer.laps.is_empty() else "—"
	var current := clock(elapsed - timer.lap_start) if timer.lap_start >= 0 else "—"
	hud.sector.text = "%s %d   %s    %s\n%s %s    %s %s" % [
		Hud.local("LAP", "圈"), timer.laps.size() + 1, current, split if timer.valid else Hud.local("INVALID", "無效"),
		Hud.local("LAST", "上圈"), last, Hud.local("BEST", "最佳"), clock(records.best_lap())]


func player_command(delta: float) -> Dictionary:
	return controls.command(delta)


func _physics_process(delta: float) -> void:
	if paused:
		return
	if _rescue_requested:
		_rescue_requested = false
		rescue()
	elapsed += delta
	cars[0].drive(player_command(delta))
	views[0].sync(delta)
	_practice()
	hud.update_car(cars[0], controls.automatic)
