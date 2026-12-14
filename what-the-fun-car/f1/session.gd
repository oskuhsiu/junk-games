extends Node3D

signal garage_requested

const Circuit = preload("res://f1/track.gd")
const Car = preload("res://f1/car.gd")
const Visual = preload("res://f1/visual.gd")
const Controls = preload("res://f1/input.gd")
const Records = preload("res://f1/records.gd")
const Timing = preload("res://f1/timing.gd")
const Pit = preload("res://f1/pit_lane.gd")
const PitStop = preload("res://f1/pit_stop.gd")
const Race = preload("res://f1/race.gd")
const Pace = preload("res://f1/pace.gd")
const Traffic = preload("res://f1/traffic.gd")
const Sound = preload("res://f1/sound.gd")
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
var sound := Sound.new()
var world := Node3D.new()
var record := ConfigFile.new()
var save_record := _save_standalone
var records: Records
var timers: Array[Timing] = []
var pits: Array[PitStop] = []
var pit_button: Button
var race: Race
var pace: Pace
var traffic: Array[Traffic] = []
var snapshots: Array[Dictionary] = []
var opponents := 3
var expert := false
var laps_required := 3
var energy_mode := false
var screen := "drive"
var split := ""


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if save_record == _save_standalone and FileAccess.file_exists("user://circuit_record.cfg"):
		var error := record.load("user://circuit_record.cfg")
		assert(error == OK)
		preferences.load_from(record)
		RaceAudio.set_volume(preferences.values.audio_volume / 100.0)
	world.process_mode = PROCESS_MODE_PAUSABLE
	add_child(world)
	if get_viewport().world_3d.environment == null:
		var sky := WorldEnvironment.new()
		sky.environment = Environment.new()
		sky.environment.background_mode = Environment.BG_SKY
		sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		sky.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		sky.environment.fog_enabled = true
		sky.environment.fog_sky_affect = 0.0
		var sun := DirectionalLight3D.new()
		sun.shadow_enabled = true
		track.light_circuit(sky.environment, sun)
		world.add_child(sky)
		world.add_child(sun)
	world.add_child(track)
	world.add_child(sound)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	controls.load_layout(record, preferences)
	hud.controls = controls
	layer.add_child(hud)
	hud.button(hud.actions, Hud.local("VIEW", "視角"), change_view)
	hud.button(hud.actions, Hud.local("RESET", "救援"), request_rescue)
	hud.button(hud.actions, Hud.local("PAUSE", "暫停"), set_paused.bind(true), true)
	pit_button = hud.pit_button
	hud.pit_requested.connect(cycle_pit)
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


func restart(competition := race != null) -> void:
	sound.stop()
	set_paused(false)
	elapsed = 0.0
	if not views.is_empty():
		views[0].mirror.queue_free()
		for car in cars:
			world.remove_child(car)
			car.queue_free()
	timers.clear()
	pits.clear()
	traffic.clear()
	snapshots.clear()
	split = ""
	hud.sector.text = ""
	hud.sector.remove_theme_color_override("font_color")
	hud.position_readout.text = ""
	hud.position_readout.size.y = 45
	_set_lights(0)
	if competition:
		race = Race.new(opponents, laps_required)
		pace = Pace.new(track, expert)
		var rules := Records.ENERGY_RULES if energy_mode else Records.RULES_VERSION
		if laps_required > 3:
			rules = Records.ENDURANCE_ENERGY_RULES if energy_mode else Records.ENDURANCE_RULES
		records = Records.new(record, save_record, controls.automatic, laps_required, opponents,
			"Expert" if expert else "Club", rules)
	else:
		race = null
		pace = Pace.new(track, true)
		records = Records.new(record, save_record, controls.automatic)
	cars.clear()
	views.clear()
	for id in (opponents + 1 if race else 1):
		_spawn(id)
	views[0].add_mirror(hud)
	views[0].sync(0)
	views[0].mirror.move_to_front()
	hud.modal.move_to_front()
	pit_button.visible = not race or laps_required > 3
	_update_pit()
	hud.update_car(cars[0], controls.automatic)


func _spawn(id: int) -> void:
	var car := Car.new()
	car.track = track
	car.fit_tyres(starting_tyres.compound, starting_tyres.temperature, starting_tyres.wear)
	if race:
		car.freeze = true
		car.energy.enabled = energy_mode
		traffic.append(Traffic.new(pace, id))
	snapshots.append({})
	pits.append(PitStop.new(id, pace))
	world.add_child(car)
	car.reset_at(track.grid(id), -10.0 - id * 8.0)
	cars.append(car)
	var view := Visual.new(id, preferences)
	car.add_child(view)
	views.append(view)
	view.sync(0)
	var timer := Timing.new(id, track, race != null)
	timer.reset_sample(car.nose(), car.distance + Car.NOSE, elapsed)
	timers.append(timer)


func cycle_pit() -> void:
	if not paused and pit_button.visible:
		pits[0].cycle()
		_update_pit()


func _update_pit() -> void:
	hud.update_pit(pit_button, pits[0], cars[0], elapsed)


func request_rescue() -> void:
	_rescue_requested = true


func rescue(id := 0) -> void:
	if pits[id].active:
		return
	var car := cars[id]
	var at := car.distance
	if race:
		if race.finished(id) or race.countdown > 0:
			return
		at = timers[id].distance - Car.NOSE - 4.0
		while not _clear_road(at, id):
			at -= 8.0
		traffic[id] = Traffic.new(pace, id)
	car.reset_at(track.sample_transform(at), at)
	views[id].sync(0)
	timers[id].reset_sample(car.nose(), at + Car.NOSE, elapsed)
	split = ""
	if id == 0:
		controls.clear()


func _clear_road(at: float, id: int) -> bool:
	var candidate := track.sample_transform(at).origin
	for other in cars.size():
		if other != id and cars[other].visible and candidate.distance_squared_to(cars[other].global_position) < 64:
			return false
	return true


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
	hud.button(hud.menu, Hud.local("F1 CONTROLS", "F1 操控"), open_controls)
	hud.button(hud.menu, Hud.local("CALIBRATE", "校正"), calibrate)
	if not race:
		hud.button(hud.menu, Hud.local("AUTO", "自動換檔") if controls.automatic else Hud.local("MANUAL", "手排"), toggle_gears)
	hud.button(hud.menu, Hud.local("DEADZONE", "死區") + "   %d°" % roundi(rad_to_deg(controls.steering_deadzone)), toggle_deadzone)
	if not race:
		hud.button(hud.menu, Hud.local("END PRACTICE", "結束練習"), summary)
	else:
		hud.button(hud.menu, Hud.local("SOLO PRACTICE", "單車自開"), restart.bind(false))
	hud.button(hud.menu, Hud.local("RACE SETUP", "對戰設定"), race_setup)
	hud.button(hud.menu, Hud.local("RESTART", "重新開始"), restart)
	hud.button(hud.menu, Hud.local("GARAGE", "回車庫"), leave)


func open_controls() -> void:
	screen = "controls"
	hud.edit_layout(preferences, close_controls)


func close_controls(apply: bool) -> void:
	if apply:
		if hud.follow_road:
			if record.has_section(Controls.SECTION):
				record.erase_section(Controls.SECTION)
		else:
			for key in controls.layout:
				record.set_value(Controls.SECTION, key, controls.layout[key])
		save_record.call()
	else:
		controls.load_layout(record, preferences)
	hud.end_layout()
	set_paused(true)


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
	sound.stop()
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
		get_viewport().set_input_as_handled()
		return
	if screen == "controls" and event is InputEventKey and event.keycode not in [KEY_ESCAPE, KEY_P]:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_P:
				if screen == "controls":
					close_controls(false)
					return
				if screen in ["menu", "summary", "race_setup", "final"]:
					leave()
					return
				set_paused(not paused)
			KEY_T: calibrate()
			KEY_I: cycle_pit()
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
	hud.button(hud.menu, Hud.local("SOLO PRACTICE", "單車自開"), restart.bind(false), true).grab_focus()
	hud.button(hud.menu, Hud.local("COMPUTER RACE", "電腦對戰"), race_setup)
	hud.button(hud.menu, Hud.local("GARAGE", "回車庫"), leave)


func summary(page := 0) -> void:
	screen = "summary"
	var laps := timers[0].laps
	var title := Hud.local("PRACTICE", "練習") + "    /    %d" % laps.size()
	if laps.is_empty():
		title = Hud.local("NO LAPS COMPLETED", "尚未完成一圈")
	for i in range(page * 5, mini(laps.size(), (page + 1) * 5)):
		var lap := laps[i]
		title += "\n%02d    %s    %s" % [i + 1, clock(lap.time), "" if lap.valid else Hud.local("INVALID", "無效")]
	hud.panel(title)
	if laps.size() > 5:
		hud.button(hud.menu, Hud.local("MORE", "下一頁"), summary.bind((page + 1) % ceili(laps.size() / 5.0)))
	hud.button(hud.menu, Hud.local("RETRY", "再試一次"), restart, true).grab_focus()
	hud.button(hud.menu, Hud.local("COMPUTER RACE", "電腦對戰"), race_setup)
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


func race_setup() -> void:
	if not paused:
		set_paused(true)
	screen = "race_setup"
	hud.panel(Hud.local("COMPUTER RACE", "電腦對戰"))
	hud.button(hud.menu, Hud.local("OPPONENTS", "對手") + "    %d" % opponents, _cycle_count)
	hud.button(hud.menu, "EXPERT" if expert else "CLUB", _cycle_difficulty)
	hud.button(hud.menu, Hud.local("ENERGY", "能量攻防") if energy_mode else Hud.local("STANDARD", "標準規則"), _toggle_energy)
	hud.button(hud.menu, Hud.local("LAPS", "圈數") + "    %d" % laps_required, _toggle_length)
	hud.button(hud.menu, Hud.local("RACE", "開賽") + "    %d" % laps_required + Hud.local(" LAPS", " 圈"), start_race.bind(opponents, expert, laps_required), true).grab_focus()
	hud.button(hud.menu, Hud.local("GARAGE", "回車庫"), leave)


func _cycle_count() -> void:
	opponents = opponents % 3 + 1
	race_setup()
	hud.menu.get_child(1).grab_focus()


func _cycle_difficulty() -> void:
	expert = not expert
	race_setup()
	hud.menu.get_child(2).grab_focus()


func _toggle_energy() -> void:
	energy_mode = not energy_mode
	race_setup()
	hud.menu.get_child(3).grab_focus()


func _toggle_length() -> void:
	laps_required = 6 if laps_required == 3 else 3
	race_setup()
	hud.menu.get_child(4).grab_focus()


func start_race(count: int, advanced: bool, laps := 3) -> void:
	opponents = count
	expert = advanced
	laps_required = laps
	restart(true)


func _set_lights(count: int) -> void:
	for i in track.lights.size():
		track.lights[i].visible = i < count


func _race_step(delta: float) -> void:
	var green := race.tick(delta)
	elapsed = race.elapsed
	_set_lights(race.lights)
	if not green:
		player_command(delta)
		hud.sector.text = "● ".repeat(race.lights) + "○ ".repeat(5 - race.lights)
		hud.sector.add_theme_color_override("font_color", Hud.RED)
		return
	hud.sector.remove_theme_color_override("font_color")
	for id in cars.size():
		if race.finished(id):
			snapshots[id] = {}
			continue
		var car := cars[id]
		if car.freeze:
			car.freeze = false
		if id > 0 and not pits[id].active and (traffic[id].rescue or timers[id].missed):
			rescue(id)
		snapshots[id] = pace.snapshot(car)
	var updates: Array[Dictionary] = []
	for id in cars.size():
		if race.finished(id):
			updates.append({})
			continue
		var command := player_command(delta) if id == 0 else traffic[id].command(snapshots, delta)
		if laps_required > 3:
			var stop := pits[id]
			if id > 0:
				stop.plan(cars[id], timers[id].laps, laps_required, snapshots)
			var was_active := stop.active
			command = stop.command(cars[id], snapshots, delta, command)
			if was_active and not stop.active:
				traffic[id] = Traffic.new(pace, id)
		cars[id].drive(command)
		views[id].sync(delta)
		var state := _time_car(id)
		if pits[id].active and Pit.contains(Pit.offset(cars[id].distance, track.track_length), cars[id].lateral):
			state.outside = false
		updates.append(state)
	race.update(updates)
	if not updates[0].is_empty():
		for event: Dictionary in updates[0].events:
			var sector: int = track.gates[event.gate].sector
			var reference := records.sectors()
			if not reference.is_empty():
				if sector > 0:
					split = "S%d    %+.3f" % [sector, timers[0].sectors[sector - 1] - reference[sector - 1]]
				elif event.gate == 0 and event.lap > 0:
					split = "S3    %+.3f" % (timers[0].laps.back().sectors[2] - reference[2])
	for id in cars.size():
		if race.finished(id) and cars[id].visible:
			cars[id].freeze = true
			cars[id].collision_layer = 0
			cars[id].collision_mask = 0
			cars[id].hide()
	views[0].update_overlap(cars)
	if race.done:
		hud.sector.text = ""
		hud.position_readout.text = ""
		_classification()
		return
	var index := race.order.find(0)
	var ahead := _gap(index - 1)
	var behind := _gap(index + 1)
	hud.position_readout.text = "P%d / %d     %s    %s" % [index + 1, cars.size(), ahead, behind]
	hud.sector.text = "%s %d / %d    %s\n%s" % [Hud.local("LAP", "圈"), mini(timers[0].laps.size() + 1, race.laps), race.laps, clock(elapsed), _race_message()]
	if race.finished(0):
		var live := PackedStringArray()
		for row in race.results():
			var mark := clock(row.time) if race.finished(row.id) else Hud.local("LAP ", "圈 ") + str(row.lap + 1)
			live.append("P%d   #%s   %s" % [row.position, Visual.NUMBERS[row.id], mark])
		hud.position_readout.text = "\n".join(live)


func _race_message() -> String:
	if race.finished(0):
		return Hud.local("PROVISIONAL", "暫定名次") + "   %d s" % ceili(race.grace_left)
	if timers[0].missed:
		return Hud.local("MISSED GATE   /   RESET", "漏過檢查點   /   救援")
	if race.return_position[0]:
		return Hud.local("GIVE POSITION BACK", "請讓回名次")
	if is_finite(race.grace_left):
		return Hud.local("FINISH IN", "剩餘") + "   %d s" % ceili(race.grace_left)
	if race.penalty[0]:
		return "+%d s" % race.penalty[0]
	return split if not split.is_empty() else ("EXPERT" if expert else "CLUB")


func _gap(index: int) -> String:
	if index < 0 or index >= cars.size():
		return "—"
	var gap := race.gap(0, race.order[index])
	return "—" if is_nan(gap) else "%+.3f" % gap


func _classification() -> void:
	set_paused(true)
	screen = "final"
	var title := Hud.local("RESULTS    /    TOTAL   +   GAP    /    BEST", "成績    /    總時與秒差    /    最佳圈")
	var results := race.results()
	for row in results:
		if row.id == 0:
			records.record_race(race.done, race.finished(0), row.time, row.penalty, timers[0].laps)
		var best := INF
		for index in row.lap:
			var lap: Dictionary = timers[row.id].laps[index]
			if lap.valid:
				best = minf(best, lap.time)
		var total := "DNF" if row.dnf else clock(row.total)
		if not row.dnf and row.position != 1:
			total += "   +%.3f" % (row.total - results[0].total)
		if row.penalty:
			total += "   (+%ds)" % row.penalty
		var nameplate: String = Hud.local("YOU", "你") if row.id == 0 else "#" + Visual.NUMBERS[row.id]
		title += "\nP%d    %s    %s    /    %s" % [row.position, nameplate, total, clock(best)]
	hud.panel(title)
	hud.button(hud.menu, Hud.local("RETRY", "再試一次"), restart, true).grab_focus()
	hud.button(hud.menu, Hud.local("RACE SETUP", "對戰設定"), race_setup)
	hud.button(hud.menu, Hud.local("SOLO PRACTICE", "單車自開"), restart.bind(false))
	hud.button(hud.menu, Hud.local("GARAGE", "回車庫"), leave)


func _physics_process(delta: float) -> void:
	if paused:
		return
	if _rescue_requested:
		_rescue_requested = false
		rescue()
	if race:
		_race_step(delta)
	else:
		elapsed += delta
		snapshots[0] = pace.snapshot(cars[0])
		cars[0].drive(pits[0].command(cars[0], snapshots, delta, player_command(delta)))
		views[0].sync(delta)
		_practice()
	if pit_button.visible:
		_update_pit()
	if paused or not cars[0].visible:
		sound.stop()
	else:
		sound.mix(cars, delta)
	hud.update_car(cars[0], controls.automatic)
