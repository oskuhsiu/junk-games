extends Node3D

signal garage_requested

const Racer = preload("res://scripts/circuit_opponent.gd")
const PORT := 47219
const VERSION := 1
const SEATS := ["Host", "Guest"]
enum Phase { MENU, CONNECTING, WAITING, GRID, RACING, RESULT, CLOSED }

var track: RacingTrack
var racers: Array[Racer] = []
var phase := Phase.MENU
var hosting := false
var guest := 0
var round_number := 0
var elapsed := 0.0
var gates := PackedStringArray()
var result_text := ""
var _peer := ENetMultiplayerPeer.new()
var _api := SceneMultiplayer.new()
var _controls := MotionControls.new()
var _camera := Camera3D.new()
var _status := Label.new()
var _host := Button.new()
var _join := Button.new()
var _ready_button := Button.new()
var _ready_seats := [false, false]
var _version := VERSION
var _last_heard := 0
var _last_ping := 0
var _send_in := 0.0
var _received_at := 0
var _poses: Array[Transform3D] = []
var _velocities := PackedVector3Array()


func _ready() -> void:
	_api.server_relay = false
	get_tree().set_multiplayer(_api, get_path())
	_api.connected_to_server.connect(func() -> void: _request_seat.rpc_id(1, _version))
	_api.connection_failed.connect(_end.bind("Could not reach a local host."))
	_api.peer_disconnected.connect(func(id: int) -> void:
		if hosting and id == guest and guest != 0:
			_end("Race aborted · Guest left."))
	_api.server_disconnected.connect(_end.bind("Race aborted · Host left."))
	for seat in 2:
		var racer := Racer.new()
		racer.freeze = true
		racer.set_paint(Color("f8bb39") if seat == 0 else Color("25b5ac"))
		add_child(racer)
		racer.set_physics_process(false)
		racers.append(racer)
	_grid()
	add_child(_camera)
	_camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 24)
	layer.add_child(panel)
	var backing := StyleBoxFlat.new()
	backing.bg_color = DrivingHud.INK
	backing.set_corner_radius_all(5)
	panel.add_theme_stylebox_override("panel", backing)
	var margin := MarginContainer.new()
	for edge: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 14)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)
	column.add_child(_status)
	_status.add_theme_font_override("font", AppLocale.body_font())
	_status.add_theme_color_override("font_color", DrivingHud.CREAM)
	_status.add_theme_font_size_override("font_size", 23)
	var row := HBoxContainer.new()
	column.add_child(row)
	var leave := Button.new()
	for button: Button in [_host, _join, _ready_button, leave]:
		row.add_child(button)
		button.add_theme_font_override("font", AppLocale.title_font())
		button.add_theme_font_size_override("font_size", 22)
		button.custom_minimum_size = Vector2(102, 42)
	_host.text = AppLocale.t("Host room")
	_join.text = AppLocale.t("Join room")
	_ready_button.text = AppLocale.t("Ready")
	leave.text = AppLocale.t("Garage")
	_host.pressed.connect(host_room)
	_join.pressed.connect(join_room)
	_ready_button.pressed.connect(ready_to_race)
	leave.pressed.connect(garage_requested.emit)
	_show(Phase.MENU, "Local private race · Breakwater Bay")


func _exit_tree() -> void:
	_peer.close()
	get_tree().set_multiplayer(null, get_path())


func _show(next: Phase, message: String) -> void:
	phase = next
	_status.text = AppLocale.t(message)
	_host.visible = phase == Phase.MENU
	_join.visible = phase == Phase.MENU
	_ready_button.visible = phase in [Phase.GRID, Phase.RESULT]
	_ready_button.text = AppLocale.t("Race again" if phase == Phase.RESULT else "Ready")
	_ready_button.disabled = _ready_seats[0 if hosting else 1]


func host_room(port: int = PORT) -> void:
	hosting = true
	_peer.set_bind_ip("127.0.0.1")
	if _peer.create_server(port, 8) != OK:
		_end("Could not open the local room. Another host may be using it.")
		return
	_api.multiplayer_peer = _peer
	_show(Phase.WAITING, "Room open · Waiting for guest")


func join_room(port: int = PORT, version: int = VERSION) -> void:
	_version = version
	_peer.set_bind_ip("127.0.0.1")
	if _peer.create_client("127.0.0.1", port) != OK:
		_end("Could not connect to the local host.")
		return
	_last_heard = Time.get_ticks_msec()
	_api.multiplayer_peer = _peer
	_show(Phase.CONNECTING, "Joining local room…")


@rpc("any_peer", "reliable")
func _request_seat(version: int) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	if version != VERSION:
		_refused.rpc_id(id, "Room version mismatch.")
	elif phase != Phase.WAITING:
		_refused.rpc_id(id, "Room full.")
	else:
		guest = id
		_last_heard = Time.get_ticks_msec()
		_update_grid.rpc_id(guest, false, false)
		_update_grid(false, false)


@rpc("authority", "reliable")
func _refused(reason: String) -> void:
	_end(reason)


func ready_to_race() -> void:
	if phase not in [Phase.GRID, Phase.RESULT]:
		return
	_ready_button.disabled = true
	if hosting:
		_ready_seats[0] = true
		_check_ready()
	else:
		_guest_ready.rpc_id(1, round_number)


@rpc("any_peer", "reliable")
func _guest_ready(completed_round: int) -> void:
	if hosting and multiplayer.get_remote_sender_id() == guest and completed_round == round_number and phase in [Phase.GRID, Phase.RESULT]:
		_ready_seats[1] = true
		_check_ready()


func _check_ready() -> void:
	if _ready_seats[0] and _ready_seats[1]:
		_start.rpc_id(guest, round_number + 1)
		_start(round_number + 1)
	else:
		_update_grid.rpc_id(guest, _ready_seats[0], _ready_seats[1])
		_update_grid(_ready_seats[0], _ready_seats[1])


@rpc("authority", "reliable")
func _update_grid(host_ready: bool, guest_ready: bool) -> void:
	_ready_seats = [host_ready, guest_ready]
	var detail := "Host %s   /   Guest %s" % ["ready" if host_ready else "waiting", "ready" if guest_ready else "waiting"]
	_show(Phase.RESULT if round_number > 0 else Phase.GRID, (result_text + "\n" if round_number > 0 else "") + detail)


func _grid() -> void:
	for seat in 2:
		var racer := racers[seat]
		racer.freeze = true
		racer.set_physics_process(false)
		var spawn := track.get_spawn_transform().translated_local(Vector3(-2.4 if seat == 0 else 2.4, 0, 0))
		racer.reset_to(spawn)
		racer.set_grid_progress(track.progress_at(spawn.origin))
		racer.completed_laps = 0
		racer.checkpoint = 0
		racer.finish_time = -1.0


@rpc("authority", "reliable")
func _start(number: int) -> void:
	track.reset_road_props()
	_grid()
	round_number = number
	elapsed = 0.0
	gates.clear()
	_poses.clear()
	_ready_seats = [false, false]
	_send_in = 0.0
	for racer in racers:
		racer.freeze = not hosting
		racer.set_physics_process(hosting)
		if not hosting:
			racer.collision_layer = 0
			racer.collision_mask = 0
	_show(Phase.RACING, "Race %d · Go, %s!" % [number, SEATS[0 if hosting else 1]])


func _physics_process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	if phase == Phase.CONNECTING or phase in [Phase.GRID, Phase.RACING, Phase.RESULT]:
		if now - _last_heard >= 3500:
			_end("Race aborted · Peer timed out." if phase != Phase.CONNECTING else "Could not reach a local host.")
		elif phase != Phase.CONNECTING and now - _last_ping >= 400:
			_last_ping = now
			_heartbeat.rpc_id(guest if hosting else 1)
	if phase == Phase.RACING:
		_controls.sample(delta)
		var input := Vector3(_controls.steering, _controls.throttle, _controls.brake)
		_send_in -= delta
		if hosting:
			if racers[0].finish_time < 0.0:
				racers[0].set_controls(input.x, input.y, input.z, _controls.drive_tier)
			_advance(delta)
			if _send_in <= 0.0 and phase == Phase.RACING:
				_snapshot.rpc_id(guest, round_number, racers[0].global_transform, racers[1].global_transform, racers[0].linear_velocity, racers[1].linear_velocity)
		else:
			if _send_in <= 0.0:
				_drive.rpc_id(1, round_number, input, _controls.drive_tier)
			if not _poses.is_empty():
				var age := minf(float(now - _received_at) * 0.001, 0.075)
				for seat in 2:
					racers[seat].global_transform = _poses[seat].translated(_velocities[seat] * age)
		if _send_in <= 0.0:
			_send_in = 1.0 / 30.0
	var subject := racers[0 if hosting else 1].global_transform
	_camera.global_position = subject * Vector3(0, 4.5, 9)
	_camera.look_at(subject.origin - subject.basis.z * 3.0)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _drive(number: int, input: Vector3, tier: int) -> void:
	if hosting and multiplayer.get_remote_sender_id() == guest and phase == Phase.RACING and number == round_number and racers[1].finish_time < 0.0 and input.is_finite():
		racers[1].set_controls(input.x, input.y, input.z, tier)


@rpc("any_peer", "call_remote", "unreliable", 2)
func _heartbeat() -> void:
	if phase in [Phase.GRID, Phase.RACING, Phase.RESULT] and multiplayer.get_remote_sender_id() == (guest if hosting else 1):
		_last_heard = Time.get_ticks_msec()


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snapshot(number: int, first: Transform3D, second: Transform3D, v0: Vector3, v1: Vector3) -> void:
	if phase == Phase.RACING and number == round_number:
		_poses = [first, second]
		_velocities = PackedVector3Array([v0, v1])
		_received_at = Time.get_ticks_msec()


func _advance(delta: float) -> void:
	elapsed += delta
	for seat in 2:
		var racer := racers[seat]
		var previous := racer.checkpoint
		racer.advance_checkpoint(track, delta, elapsed, 1)
		if previous != racer.checkpoint:
			_gate.rpc_id(guest, seat, racer.checkpoint)
			_gate(seat, racer.checkpoint)
	if racers[0].finish_time >= 0.0 and racers[1].finish_time >= 0.0:
		_finish.rpc_id(guest, racers[0].finish_time, racers[1].finish_time, racers[0].global_transform, racers[1].global_transform)
		_finish(racers[0].finish_time, racers[1].finish_time, racers[0].global_transform, racers[1].global_transform)


@rpc("authority", "reliable")
func _gate(seat: int, gate: int) -> void:
	gates.append("%s %d" % [SEATS[seat], gate])
	_status.text = "Race %d · %s passed gate %d / %d" % [round_number, SEATS[seat], gate, track.checkpoint_offsets.size()]


@rpc("authority", "reliable")
func _finish(first: float, second: float, pose0: Transform3D, pose1: Transform3D) -> void:
	for seat in 2:
		racers[seat].freeze = true
		racers[seat].set_physics_process(false)
	racers[0].global_transform = pose0
	racers[1].global_transform = pose1
	var winner := 0 if first <= second else 1
	var times := [first, second]
	result_text = "P1  %s  %.3f s\nP2  %s  %.3f s" % [SEATS[winner], times[winner], SEATS[1 - winner], times[1 - winner]]
	_show(Phase.RESULT, result_text)


func _end(reason: String) -> void:
	if phase == Phase.CLOSED:
		return
	for racer in racers:
		racer.freeze = true
	_show(Phase.CLOSED, reason)
	_peer.close.call_deferred()
