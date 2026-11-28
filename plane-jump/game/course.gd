extends Node3D

signal hazard_triggered(kind: StringName)

const RouteExtension := preload("res://route_extension.gd")
const MagmaRoute := preload("res://magma_route.gd")
const Runner := preload("res://runner.gd")
const PULSE_SOLID_FRACTION := 0.66
const GEYSER_WARNING := 0.55
const GEYSER_ERUPTION := 0.72
const SINK_LIMIT := 4.5
const TILT_LIMIT := 16.0 * PI / 180.0
const SCORCH_TIME := 1.15
const SWEEPER_HEIGHT := 0.42

var route: StringName = &"sky"
var rider: CharacterBody3D
var pads: Array[PhysicsBody3D] = []
var checkpoints := PackedInt32Array()
var sector_titles := PackedStringArray([
	"Apron", "Cargo Steps", "Rib Walk", "Cable Ferry", "Postmarked", "Switchback",
	"Broken Formation", "Crosswind", "Loft Stairs", "Night Freight", "Relay Run", "Bay Approach"
])

var _sector_yaws: Array[float] = [0.0, 0.0, 0.0, -PI / 2.0, -PI / 2.0, 0.0, PI / 2.0, PI / 2.0, 0.0, 0.0, -PI / 2.0, 0.0]
var _moving: Array[PhysicsBody3D] = []
var _pulses: Array[PhysicsBody3D] = []
var _nearby_movers: Array[PhysicsBody3D] = []
var _nearby_pulses: Array[PhysicsBody3D] = []
var _cracking: Array[PhysicsBody3D] = []
var _fixtures: Array[PhysicsBody3D] = []
var _nearby_fixtures: Array[PhysicsBody3D] = []
var _used_vent: PhysicsBody3D
var _active_sector := -1
var _elapsed := 0.0

func _ready() -> void:
	var layouts: Array = [
		[
			[0.0, 0.0, 4.8, 4.2, 1.4, &"deck"],
			[0.0, 0.25, 4.4, 3.6, 1.7, &"deck"],
			[1.2, 0.0, 4.0, 3.5, 1.9, &"deck"],
			[1.5, 0.35, 3.8, 3.2, 2.0, &"deck"],
			[0.0, 0.0, 5.2, 5.4, 2.2, &"deck"],
			[-1.4, -0.25, 4.0, 3.5, 2.0, &"deck"],
			[-1.3, 0.0, 3.6, 3.2, 2.3, &"deck"],
			[0.0, 0.4, 3.8, 4.3, 2.5, &"deck"],
			[0.0, 0.0, 5.8, 5.0, 2.2, &"deck"]
		],
		[
			[1.0, 0.55, 4.2, 3.8, 1.7, &"deck"],
			[1.0, 0.65, 3.8, 3.3, 1.8, &"deck"],
			[0.0, 0.7, 3.5, 3.3, 1.9, &"deck"],
			[-1.6, 0.0, 5.4, 5.4, 2.4, &"deck"],
			[-1.8, -0.35, 4.2, 3.6, 2.4, &"deck"],
			[-1.3, -0.4, 3.6, 3.4, 2.6, &"deck"],
			[0.0, 0.6, 3.4, 3.5, 1.8, &"deck"],
			[0.9, 0.7, 3.8, 3.4, 1.8, &"deck"],
			[0.0, 0.0, 6.0, 5.6, 2.5, &"deck"]
		],
		[
			[0.0, 0.0, 2.5, 5.8, 1.9, &"beam"],
			[0.0, 0.2, 2.0, 4.8, 2.1, &"beam"],
			[0.0, 0.0, 1.75, 5.4, 2.2, &"beam"],
			[1.1, 0.0, 4.8, 4.6, 2.3, &"deck"],
			[1.5, 0.4, 4.6, 2.2, 2.1, &"beam"],
			[1.8, 0.0, 4.8, 2.0, 2.2, &"beam"],
			[0.0, -0.3, 2.1, 5.8, 2.3, &"beam"],
			[-0.6, 0.0, 1.8, 5.2, 2.4, &"beam"],
			[0.0, 0.0, 6.0, 5.2, 2.0, &"deck"]
		],
		[
			[0.0, 0.0, 4.8, 4.6, 1.8, &"deck"],
			[0.0, 0.0, 3.8, 4.0, 2.0, &"shuttle", 1.1, 6.0],
			[1.5, 0.0, 5.8, 5.4, 2.2, &"deck"],
			[0.0, 0.3, 4.0, 3.8, 1.8, &"lift", 0.4, 5.6],
			[0.0, 0.35, 4.8, 4.8, 1.9, &"deck"],
			[-1.2, 0.0, 3.6, 4.2, 2.0, &"shuttle", 1.3, 6.8],
			[-1.5, 0.0, 5.4, 5.4, 2.0, &"deck"],
			[0.0, -0.2, 3.8, 4.6, 2.2, &"lift", 0.45, 6.2],
			[0.0, 0.0, 6.0, 5.6, 2.0, &"deck"]
		],
		[
			[0.0, 0.0, 4.5, 4.8, 1.8, &"crumble"],
			[0.0, 0.15, 5.0, 5.6, 2.0, &"deck"],
			[1.3, 0.2, 4.0, 4.0, 2.1, &"crumble"],
			[1.5, 0.0, 4.2, 3.8, 2.2, &"crumble"],
			[0.8, 0.0, 5.8, 5.6, 2.3, &"deck"],
			[-1.3, -0.3, 3.8, 3.8, 2.3, &"crumble"],
			[-1.6, 0.3, 4.0, 3.8, 2.0, &"deck"],
			[-1.0, 0.0, 3.8, 4.2, 2.4, &"crumble"],
			[0.0, 0.0, 6.0, 5.5, 2.1, &"deck"]
		],
		[
			[2.6, 0.0, 5.2, 3.4, 2.2, &"deck"],
			[3.4, 0.25, 5.0, 3.2, 2.2, &"deck"],
			[3.6, 0.2, 4.8, 3.3, 2.3, &"deck"],
			[2.0, 0.0, 6.4, 5.6, 2.0, &"deck"],
			[-2.5, 0.0, 5.0, 3.4, 2.3, &"deck"],
			[-3.5, -0.3, 4.8, 3.4, 2.4, &"deck"],
			[-3.6, 0.0, 4.8, 3.4, 2.4, &"deck"],
			[-2.2, 0.45, 3.8, 4.8, 2.0, &"deck"],
			[0.0, 0.0, 6.4, 5.8, 2.5, &"deck"]
		],
		[
			[-1.0, 0.3, 3.8, 3.6, 2.3, &"deck"],
			[-1.4, 0.0, 3.8, 3.4, 2.5, &"crumble"],
			[-1.1, -0.2, 2.0, 5.2, 2.3, &"beam"],
			[0.0, 0.0, 5.8, 5.4, 2.6, &"deck"],
			[1.5, 0.55, 3.8, 3.4, 2.0, &"deck"],
			[1.4, 0.0, 3.8, 3.6, 2.4, &"crumble"],
			[0.8, -0.4, 4.2, 3.6, 2.8, &"deck"],
			[0.0, 0.0, 1.9, 5.4, 2.4, &"beam"],
			[0.0, 0.0, 6.0, 5.5, 2.2, &"deck"]
		],
		[
			[1.5, 0.0, 4.8, 4.8, 2.2, &"deck"],
			[1.6, 0.0, 3.8, 4.0, 2.2, &"shuttle", 1.4, 7.2],
			[1.4, 0.0, 4.4, 4.8, 2.3, &"deck"],
			[0.0, 0.25, 2.2, 5.6, 2.0, &"beam"],
			[-0.7, 0.0, 5.8, 5.8, 2.5, &"deck"],
			[-1.3, 0.0, 3.8, 4.2, 2.2, &"shuttle", 1.2, 6.4],
			[-1.6, -0.3, 4.4, 4.2, 2.3, &"deck"],
			[-0.8, 0.0, 3.8, 4.4, 2.2, &"shuttle", 1.25, 7.0],
			[0.0, 0.0, 6.2, 5.8, 2.0, &"deck"]
		],
		[
			[0.0, 0.6, 4.2, 3.8, 1.8, &"deck"],
			[0.8, 0.7, 3.8, 3.6, 1.8, &"deck"],
			[0.8, 0.65, 3.8, 3.6, 1.9, &"deck"],
			[0.0, 0.15, 4.2, 4.2, 1.8, &"lift", 0.45, 6.0],
			[0.0, 0.2, 5.8, 5.8, 1.8, &"deck"],
			[-1.0, 0.6, 3.8, 3.5, 1.9, &"deck"],
			[-0.8, 0.6, 3.6, 3.6, 1.9, &"deck"],
			[0.0, 0.1, 4.0, 4.4, 2.0, &"lift", 0.4, 6.4],
			[0.0, 0.0, 6.0, 5.6, 1.9, &"deck"]
		],
		[
			[-1.4, -0.2, 4.2, 3.8, 2.6, &"deck"],
			[-1.6, -0.3, 4.0, 3.6, 2.8, &"crumble"],
			[-1.2, 0.0, 3.8, 3.6, 2.6, &"crumble"],
			[0.0, 0.3, 5.6, 6.4, 2.1, &"deck"],
			[1.5, 0.0, 4.8, 2.1, 2.3, &"beam"],
			[1.8, -0.3, 4.8, 2.0, 2.6, &"beam"],
			[1.2, 0.0, 4.0, 3.8, 2.7, &"crumble"],
			[0.0, 0.0, 3.8, 4.6, 2.3, &"shuttle", 1.1, 6.8],
			[0.0, 0.0, 6.4, 6.0, 2.2, &"deck"]
		],
		[
			[0.8, 0.25, 3.8, 3.8, 2.3, &"crumble"],
			[1.1, 0.0, 3.6, 3.6, 2.5, &"crumble"],
			[0.0, 0.0, 4.0, 4.4, 2.1, &"lift", 0.4, 5.8],
			[0.0, 0.2, 5.8, 5.6, 1.9, &"deck"],
			[-1.0, 0.0, 2.0, 5.6, 2.4, &"beam"],
			[-0.8, -0.25, 3.8, 3.8, 2.5, &"crumble"],
			[0.0, 0.0, 3.8, 4.2, 2.2, &"shuttle", 1.2, 6.6],
			[1.2, 0.3, 4.2, 4.4, 2.0, &"deck"],
			[0.0, 0.0, 6.2, 6.4, 2.6, &"deck"]
		],
		[
			[1.2, 0.5, 4.0, 3.8, 2.0, &"deck"],
			[1.3, 0.0, 3.8, 3.8, 2.5, &"crumble"],
			[0.0, 0.0, 2.1, 5.6, 2.4, &"beam"],
			[-0.8, 0.1, 4.2, 4.4, 1.9, &"lift", 0.4, 6.4],
			[0.0, 0.1, 6.2, 6.0, 1.9, &"deck"],
			[-1.2, -0.3, 3.8, 4.4, 2.4, &"shuttle", 1.15, 7.0],
			[-1.0, 0.0, 4.0, 4.0, 2.4, &"crumble"],
			[0.0, 0.35, 4.4, 4.8, 2.5, &"deck"],
			[0.0, 0.0, 6.4, 7.0, 2.8, &"deck"]
		]
	]
	var bay_arrival := -1
	var winds := {}
	var extension: Array[Dictionary]
	if route == &"magma":
		layouts.clear()
		sector_titles.clear()
		_sector_yaws.clear()
		extension = MagmaRoute.levels()
	else:
		bay_arrival = layouts.size()
		winds = {7: {0: 0.9, 2: 1.25, 5: -1.15, 7: -1.4}, 10: {6: 1.25}, 11: {5: -1.3}}
		extension = RouteExtension.levels()
	for level in extension:
		winds[layouts.size()] = level.get("winds", {})
		layouts.append(level.steps)
		sector_titles.append(level.title)
		_sector_yaws.append(level.yaw)
	var cursor := Vector3.ZERO
	var last_depth := 0.0
	for sector in layouts.size():
		var checkpoint_width := 12.0 if sector > 0 and _sector_yaws[sector] != _sector_yaws[sector - 1] else 7.6
		var checkpoint_size := Vector2.ONE * checkpoint_width
		var arrival_gap := 2.3
		if sector == bay_arrival:
			checkpoint_size = Vector2(11.0, 12.0)
			arrival_gap = 2.6
		if sector > 0:
			cursor += Vector3(0.0, 0.0, -(last_depth * 0.5 + arrival_gap + checkpoint_size.y * 0.5)).rotated(Vector3.UP, _sector_yaws[sector - 1])
		checkpoints.append(pads.size())
		_add_pad(cursor, checkpoint_size, &"checkpoint", sector)
		last_depth = checkpoint_size.y
		var steps: Array = layouts[sector]
		var sector_winds: Dictionary = winds.get(sector, {})
		for step_index in steps.size():
			var step: Array = steps[step_index]
			cursor += Vector3(step[0], step[1], -(last_depth * 0.5 + step[4] + step[3] * 0.5)).rotated(Vector3.UP, _sector_yaws[sector])
			var kind: StringName = step[5]
			var pad := _add_pad(cursor, Vector2(step[2], step[3]), kind, sector)
			match kind:
				&"shuttle", &"lift", &"orbit", &"ferry":
					pad.set_meta(&"motion_amplitude", float(step[6]))
					pad.set_meta(&"motion_period", float(step[7]))
				&"belt", &"crossbelt":
					var axis := Vector3.RIGHT if kind == &"crossbelt" else Vector3.FORWARD
					pad.set_meta(&"belt_speed", float(step[6]))
					(pad as StaticBody3D).constant_linear_velocity = axis.rotated(Vector3.UP, _sector_yaws[sector]) * float(step[6])
				&"pulse":
					pad.set_meta(&"pulse_period", float(step[6]))
					pad.set_meta(&"pulse_offset", float(step[7]))
					pad.set_meta(&"pulse_warning", false)
					_pulses.append(pad)
				&"geyser":
					pad.set_meta(&"period", float(step[6]))
					pad.set_meta(&"offset", float(step[7]))
				&"spinner":
					pad.set_meta(&"period", float(step[6]))
					pad.set_meta(&"offset", float(sector % 7) / 7.0)
					pad.set_meta(&"sweep_radius", minf(step[2], step[3]) * 0.39)
				&"scorch":
					pad.set_meta(&"heat", 0.0)
			if sector_winds.has(step_index):
				pad.set_meta(&"crosswind", Vector3.RIGHT.rotated(Vector3.UP, _sector_yaws[sector]) * float(sector_winds[step_index]))
			last_depth = step[3]
	cursor += Vector3(0.0, 0.0, -(last_depth * 0.5 + 2.6 + 6.0)).rotated(Vector3.UP, _sector_yaws[-1])
	_add_pad(cursor, Vector2(11.0, 12.0), &"finish", layouts.size() - 1)
	for index in pads.size() - 1:
		pads[index].set_meta(&"heading", _yaw_between(pads[index].position, pads[index + 1].position))
	pads[-1].set_meta(&"heading", _sector_yaws[-1])
	focus_sector(0)

func _add_pad(top: Vector3, local_footprint: Vector2, kind: StringName, sector: int) -> PhysicsBody3D:
	var yaw := _sector_yaws[sector]
	var footprint := local_footprint if is_zero_approx(yaw) else Vector2(local_footprint.y, local_footprint.x)
	var body: PhysicsBody3D
	if kind in [&"shuttle", &"lift", &"orbit", &"ferry", &"sinker", &"tilt"]:
		var platform := AnimatableBody3D.new()
		platform.sync_to_physics = false
		body = platform
		body.set_meta(&"rest_position", top)
		if kind in [&"shuttle", &"lift", &"orbit", &"ferry"]:
			_moving.append(body)
			var axis := Vector3.FORWARD if kind == &"ferry" else Vector3.RIGHT
			body.set_meta(&"motion_axis", Vector3.UP if kind == &"lift" else axis.rotated(Vector3.UP, yaw))
	else:
		body = StaticBody3D.new()
	if kind in [&"sinker", &"tilt", &"scorch", &"geyser", &"spinner"]:
		_fixtures.append(body)
	body.name = "%02d_%02d_%s" % [sector + 1, pads.size() - checkpoints[sector], kind]
	body.position = top
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta(&"index", pads.size())
	body.set_meta(&"kind", kind)
	body.set_meta(&"footprint", footprint)
	body.set_meta(&"local_footprint", local_footprint)
	body.set_meta(&"course_yaw", yaw)
	body.set_meta(&"sector", sector)
	var collider := CollisionShape3D.new()
	if kind == &"drum":
		var drum := CylinderShape3D.new()
		drum.radius = local_footprint.x * 0.5
		drum.height = 0.7
		collider.shape = drum
		if route == &"magma":
			collider.position.y = -0.35
	else:
		var deck := BoxShape3D.new()
		deck.size = Vector3(footprint.x, 0.7, footprint.y)
		collider.shape = deck
	collider.position.y = -0.35
	body.add_child(collider)
	var visual := Node3D.new()
	visual.name = "Visual"
	body.add_child(visual)
	add_child(body)
	pads.append(body)
	if kind == &"crumble":
		body.set_meta(&"crumble_state", &"idle")
		body.set_meta(&"crumble_timer", 0.0)
	return body

func focus_sector(sector: int) -> void:
	if sector == _active_sector:
		return
	_active_sector = sector
	_nearby_movers.clear()
	_nearby_pulses.clear()
	_nearby_fixtures.clear()
	for body in _moving:
		if absi(int(body.get_meta(&"sector")) - sector) <= 2:
			_nearby_movers.append(body)
	for body in _pulses:
		if absi(int(body.get_meta(&"sector")) - sector) <= 2:
			_nearby_pulses.append(body)
	for body in _fixtures:
		if absi(int(body.get_meta(&"sector")) - sector) <= 2:
			_nearby_fixtures.append(body)
	_update_platforms()

func pulse_phase(body: PhysicsBody3D, seconds_ahead := 0.0) -> float:
	var period: float = body.get_meta(&"pulse_period")
	var offset: float = body.get_meta(&"pulse_offset")
	return fposmod((_elapsed + seconds_ahead) / period + offset, 1.0)

func moving_position(body: PhysicsBody3D, seconds_ahead := 0.0) -> Vector3:
	var origin: Vector3 = body.get_meta(&"rest_position")
	var axis: Vector3 = body.get_meta(&"motion_axis")
	var amplitude: float = body.get_meta(&"motion_amplitude")
	var period: float = body.get_meta(&"motion_period")
	var angle := (_elapsed + seconds_ahead) * TAU / period
	var kind: StringName = body.get_meta(&"kind")
	var offset := axis * sin(angle) * amplitude
	if kind == &"ferry":
		offset = -axis * cos(angle) * amplitude
	elif kind == &"orbit":
		offset += Vector3.UP.cross(axis) * cos(angle) * amplitude * 0.65
	return origin + offset

func _update_platforms() -> void:
	for body in _nearby_movers:
		body.position = moving_position(body)
	for body in _nearby_pulses:
		var phase := pulse_phase(body)
		var solid := phase < PULSE_SOLID_FRACTION
		var warning := solid and (PULSE_SOLID_FRACTION - phase) * float(body.get_meta(&"pulse_period")) < 1.0
		var visual := body.get_node(^"Visual") as Node3D
		if visual.visible != solid:
			visual.visible = solid
			body.collision_layer = 1 if solid else 0
		if warning != bool(body.get_meta(&"pulse_warning")):
			body.set_meta(&"pulse_warning", warning)
			var beacon := visual.get_node_or_null(^"PulseBeacon") as Node3D
			if beacon:
				beacon.visible = warning
		visual.position.y = -0.035 * (1.0 - cos(_elapsed * 24.0)) if warning else 0.0

func _physics_process(delta: float) -> void:
	_elapsed += delta
	_update_platforms()
	if route == &"magma":
		_update_fixtures(delta)
	for i in range(_cracking.size() - 1, -1, -1):
		var body := _cracking[i]
		var state: StringName = body.get_meta(&"crumble_state")
		var timer: float = body.get_meta(&"crumble_timer") + delta
		body.set_meta(&"crumble_timer", timer)
		if state == &"warning":
			var pulse := 1.0 + 0.045 * sin(timer * 24.0)
			body.get_node("Visual").scale = Vector3(pulse, 1.0, pulse)
			if timer >= 1.65:
				body.set_meta(&"crumble_state", &"gone")
				body.set_meta(&"crumble_timer", 0.0)
				body.collision_layer = 0
				body.hide()
		elif timer >= 3.2:
			_restore_crumble(body)
			_cracking.remove_at(i)

func fixture_phase(body: PhysicsBody3D, seconds_ahead := 0.0) -> float:
	return fposmod((_elapsed + seconds_ahead) / float(body.get_meta(&"period")) + float(body.get_meta(&"offset")), 1.0)

func spinner_heading(body: PhysicsBody3D) -> float:
	return fixture_phase(body) * TAU + float(body.get_meta(&"course_yaw"))

func _update_fixtures(delta: float) -> void:
	var playing: bool = rider.active and not rider.falling
	rider.tilt_drift = Vector3.ZERO
	for body in _nearby_fixtures:
		var index: int = body.get_meta(&"index")
		var occupied: bool = playing and rider.floor_index == index and rider.is_on_floor()
		match body.get_meta(&"kind"):
			&"sinker":
				var rest: Vector3 = body.get_meta(&"rest_position")
				var depth := rest.y - body.position.y
				if occupied:
					body.position.y -= 1.9 * delta
					if rest.y - body.position.y >= SINK_LIMIT:
						hazard_triggered.emit(&"sinker")
						return
				elif depth > 0.0:
					body.position.y = move_toward(body.position.y, rest.y, 2.35 * delta)
			&"tilt":
				var yaw: float = body.get_meta(&"course_yaw")
				var angles := Vector2.ZERO
				if occupied:
					var local := (rider.position - body.position).rotated(Vector3.UP, -yaw)
					var footprint: Vector2 = body.get_meta(&"local_footprint")
					angles = (Vector2(local.z / footprint.y, -local.x / footprint.x) * 2.35).limit_length() * TILT_LIMIT
				var heading := Basis(Vector3.UP, yaw)
				var target := heading * Basis.from_euler(Vector3(angles.x, 0.0, angles.y)) * heading.inverse()
				if occupied or not body.basis.is_equal_approx(Basis.IDENTITY):
					body.basis = body.basis.slerp(target, 1.0 - exp(-6.0 * delta))
					if not occupied and body.basis.is_equal_approx(Basis.IDENTITY):
						body.basis = Basis.IDENTITY
				if occupied:
					var normal := body.basis.y
					rider.tilt_drift = Vector3(normal.x, 0.0, normal.z) * 3.5
			&"scorch":
				var heat: float = body.get_meta(&"heat")
				if occupied or heat > 0.0:
					heat = clampf(heat + (1.0 / SCORCH_TIME if occupied else -2.9) * delta, 0.0, 1.0)
					body.set_meta(&"heat", heat)
					if heat >= 1.0:
						hazard_triggered.emit(&"scorch")
						return
			&"geyser":
				var offset := rider.position - body.position
				var radial := Vector2(offset.x, offset.z).length()
				var footprint: Vector2 = body.get_meta(&"footprint")
				var vent_width: float = body.get_meta(&"local_footprint").x
				var over_pad := absf(offset.x) < footprint.x * 0.5 + 0.32 and absf(offset.z) < footprint.y * 0.5 + 0.32
				var erupting := fixture_phase(body) >= GEYSER_ERUPTION
				if _used_vent == body and (not erupting or not over_pad):
					_used_vent = null
				var above: bool = rider.floor_index < 0 and offset.y >= 0.55 and offset.y <= 3.4 and radial <= vent_width * 0.43
				if playing and erupting and _used_vent != body and (occupied or above):
					_used_vent = body
					rider.launch(Runner.GEYSER_SPEED)
			&"spinner":
				var offset := rider.position - body.position
				if playing and offset.y >= -0.10 and offset.y < 0.72:
					var axis := Vector3.RIGHT.rotated(Vector3.UP, spinner_heading(body))
					var radius: float = body.get_meta(&"sweep_radius")
					var reach := clampf(offset.dot(axis), -radius, radius)
					var separation := Vector2(offset.x - axis.x * reach, offset.z - axis.z * reach)
					if separation.length_squared() < 0.40 * 0.40:
						hazard_triggered.emit(&"spinner")
						return

func spawn_position(checkpoint: int) -> Vector3:
	return pads[checkpoints[checkpoint]].position + Vector3.UP * 0.06

func spawn_yaw(checkpoint: int) -> float:
	return pads[checkpoints[checkpoint]].get_meta(&"heading")

func _yaw_between(from: Vector3, to: Vector3) -> float:
	var direction := to - from
	return atan2(-direction.x, -direction.z)

func footfall(index: int) -> void:
	var body := pads[index]
	if body.get_meta(&"kind") == &"crumble" and body.get_meta(&"crumble_state") == &"idle":
		body.set_meta(&"crumble_state", &"warning")
		body.set_meta(&"crumble_timer", 0.0)
		_cracking.append(body)

func _restore_crumble(body: PhysicsBody3D) -> void:
	body.get_node(^"Visual").scale = Vector3.ONE
	body.show()
	body.collision_layer = 1
	body.set_meta(&"crumble_state", &"idle")
	body.set_meta(&"crumble_timer", 0.0)

func reset_obstacles() -> void:
	_elapsed = 0.0
	_update_platforms()
	for body in _cracking:
		_restore_crumble(body)
	_cracking.clear()
	_used_vent = null
	for body in _fixtures:
		match body.get_meta(&"kind"):
			&"sinker":
				body.position = body.get_meta(&"rest_position")
			&"tilt":
				body.basis = Basis.IDENTITY
			&"scorch":
				body.set_meta(&"heat", 0.0)
