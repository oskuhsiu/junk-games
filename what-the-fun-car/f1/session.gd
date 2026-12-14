extends Node3D

signal garage_requested

const Circuit = preload("res://f1/track.gd")
const Car = preload("res://f1/car.gd")
const Visual = preload("res://f1/visual.gd")
const Controls = preload("res://f1/input.gd")
const Hud = preload("res://f1/hud.gd")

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


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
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
	world.add_child(car)
	car.reset_at(track.grid(id), -10.0 - id * 8.0)
	cars.append(car)
	var view := Visual.new(id, preferences)
	car.add_child(view)
	views.append(view)
	view.sync(0)


func request_rescue() -> void:
	_rescue_requested = true


func rescue(id := 0) -> void:
	var car := cars[id]
	var at := car.distance
	car.reset_at(track.sample_transform(at), at)
	views[id].sync(0)
	if id == 0:
		controls.clear()


func change_view() -> void:
	views[0].set_chase(not views[0].chase)
	views[0].sync(0)


func set_paused(value: bool) -> void:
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
	hud.button(hud.menu, Hud.local("RESTART", "重新開始"), restart)
	hud.button(hud.menu, Hud.local("GARAGE", "回車庫"), leave)


func toggle_gears() -> void:
	controls.automatic = not controls.automatic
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
			KEY_ESCAPE, KEY_P: set_paused(not paused)
			KEY_T: calibrate()
			KEY_C:
				if not paused:
					change_view()
			KEY_BACKSPACE:
				if not paused:
					request_rescue()
	if not paused:
		controls.handle(event)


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
	hud.update_car(cars[0], controls.automatic)
