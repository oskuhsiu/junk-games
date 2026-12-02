extends Node3D

const FABRIC = preload("res://scripts/rider/rider_fabric.gdshader")
const DECK = preload("res://scripts/rider/rider_deck.gdshader")
const DUST = preload("res://scripts/rider/rider_dust.gdshader")
const CONTACT_SHADOW = preload("res://scripts/rider/contact_shadow.gdshader")
const WHEEL_RADIUS := 0.052
const DECK_HALF_LENGTH := 0.668
const DECK_HEIGHT := 0.118
const THIGH := 0.352
const SHIN := 0.357
const UPPER_ARM := 0.274
const FOREARM := 0.249

class Leg:
	var shoe: Node3D
	var shorts: MeshInstance3D
	var thigh: MeshInstance3D
	var shin: MeshInstance3D

class Arm:
	var sleeve: MeshInstance3D
	var upper: MeshInstance3D
	var lower: MeshInstance3D
	var hand: Node3D

var _body: Node3D
var _board: Node3D
var _shirt: MeshInstance3D
var _shorts: MeshInstance3D
var _neck: MeshInstance3D
var _head: Node3D
var _pony: Node3D
var _cloth: Array[ShaderMaterial] = []
var _shadow: MeshInstance3D
var _shadow_ink: ShaderMaterial
var _dust: Array[CPUParticles3D] = []
var _wheels: Array[Node3D] = []
var _legs: Array[Leg] = []
var _arms: Array[Arm] = []
var _sphere := SphereMesh.new()
var _steer := 0.0
var _tuck := 0.0
var _slide := 0.0
var _spin := 0.0
var _time := 0.0
var _crest_age := 0.0
var _crest_load := 0.0
var _unload := 0.0
var _landing_age := -1.0
var _landing_strength := 0.0
var landing_compression_m := 0.0
var landing_rebound_m := 0.0
var _rock_age := -1.0
var _rock_side := 0.0
var _impact_dust: CPUParticles3D
var _pebbles: CPUParticles3D
var _was_falling := false
var _rock_first_frame := false
var _strike_visuals: Node3D
var _impact_wedge: MeshInstance3D
var _impact_ink: ShaderMaterial
var _impact_chips: Array[MeshInstance3D] = []

func _ready() -> void:
	_sphere.radial_segments = 12
	_sphere.rings = 8
	_sphere.radius = 0.5
	_sphere.height = 1.0
	var skin := _mat(Color("#bc825e"), 0.77)
	var ear := _mat(Color("#aa674d"), 0.8)
	var hair := _mat(Color("#252029"), 0.84)
	var hair_light := _mat(Color("#382b30"), 0.76)
	var white := _fabric(Color("#e3e0d4"))
	var jersey := _fabric(Color("#e3e0d4"), true)
	_cloth.assign([jersey, white])
	var sage := _fabric(Color("#a6b596"))
	var sole := _mat(Color("#ede4d1"), 0.88)
	var rubber := _mat(Color("#292e32"), 0.91)
	var suede := _mat(Color("#4c6665"), 0.9)
	var lace := _mat(Color("#f9f5e8"), 0.92)
	var red := _mat(Color("#db4222"), 0.5)
	_board = Node3D.new()
	_board.name = "Longboard"
	add_child(_board)
	_build_board()
	_body = Node3D.new()
	_body.name = "Athlete"
	add_child(_body)
	_shorts = _loft(_body, sage, [
		Vector4(-0.110, 0.095, 0.101, -0.010),
		Vector4(-0.067, 0.146, 0.119, -0.013),
		Vector4(0.020, 0.154, 0.114, -0.004),
		Vector4(0.081, 0.135, 0.097, 0.004),
		Vector4(0.093, 0.112, 0.085, 0.004)], 20)
	_shirt = _loft(_body, jersey, [
		Vector4(-0.023, 0.147, 0.106, 0.006),
		Vector4(-0.008, 0.164, 0.123, 0.005),
		Vector4(0.135, 0.165, 0.123, 0.015),
		Vector4(0.305, 0.152, 0.111, 0.022),
		Vector4(0.458, 0.158, 0.113, 0.012),
		Vector4(0.632, 0.176, 0.111, -0.002),
		Vector4(0.806, 0.198, 0.111, -0.003),
		Vector4(0.919, 0.179, 0.100, -0.005),
		Vector4(1.011, 0.111, 0.074, -0.002),
		Vector4(1.048, 0.064, 0.059, -0.002)], 24)
	_neck = _loft(_body, skin, [
		Vector4(0.0, 0.061, 0.055, 0.0),
		Vector4(0.40, 0.054, 0.049, 0.0),
		Vector4(1.0, 0.047, 0.045, 0.0)], 12)
	_head = Node3D.new()
	_body.add_child(_head)
	_build_head(skin, ear, hair, hair_light, red)
	for side: int in [-1, 1]:
		var leg := Leg.new()
		leg.shorts = _loft(_body, sage, [
			Vector4(-0.098, 0.096, 0.105, 0.005),
			Vector4(0.089, 0.111, 0.114, 0.004),
			Vector4(0.346, 0.102, 0.108, -0.003),
			Vector4(0.653, 0.091, 0.101, -0.006),
			Vector4(0.737, 0.084, 0.091, -0.004)], 16)
		leg.thigh = _loft(_body, skin, [
			Vector4(0.480, 0.078, 0.079, 0.0),
			Vector4(0.760, 0.071, 0.071, 0.0),
			Vector4(0.997, 0.065, 0.065, -0.005),
			Vector4(1.113, 0.045, 0.050, -0.002)], 14)
		leg.shin = _loft(_body, skin, [
			Vector4(-0.14, 0.049, 0.051, -0.009),
			Vector4(0.02, 0.063, 0.064, -0.008),
			Vector4(0.265, 0.067, 0.067, 0.011),
			Vector4(0.425, 0.067, 0.065, 0.002),
			Vector4(0.729, 0.045, 0.049, -0.002),
			Vector4(1.055, 0.036, 0.037, 0.0)], 14)
		leg.shoe = _make_shoe(sole, rubber, suede, lace, red)
		_legs.append(leg)
		var arm := Arm.new()
		arm.sleeve = _loft(_body, white, [
			Vector4(-0.17, 0.036, 0.044, 0.0),
			Vector4(-0.06, 0.078, 0.085, 0.0),
			Vector4(0.20, 0.083, 0.087, 0.0),
			Vector4(0.49, 0.069, 0.073, -0.004),
			Vector4(0.57, 0.070, 0.074, -0.004),
			Vector4(0.60, 0.062, 0.066, -0.004)], 14)
		arm.upper = _loft(_body, skin, [
			Vector4(0.25, 0.053, 0.055, 0.0),
			Vector4(0.60, 0.052, 0.052, 0.0),
			Vector4(0.98, 0.043, 0.044, 0.0),
			Vector4(1.122, 0.028, 0.034, 0.0)], 12)
		arm.lower = _loft(_body, skin, [
			Vector4(-0.14, 0.027, 0.030, 0.0),
			Vector4(0.03, 0.043, 0.046, 0.0),
			Vector4(0.24, 0.046, 0.042, 0.0),
			Vector4(0.52, 0.035, 0.036, 0.0),
			Vector4(1.031, 0.027, 0.027, 0.0)], 12)
		arm.hand = Node3D.new()
		_body.add_child(arm.hand)
		_loft(arm.hand, skin, [
			Vector4(-0.019, 0.023, 0.021, 0.0),
			Vector4(0.008, 0.030, 0.022, 0.0),
			Vector4(0.042, 0.038, 0.026, -0.004),
			Vector4(0.073, 0.032, 0.021, -0.012),
			Vector4(0.098, 0.019, 0.016, -0.021),
			Vector4(0.106, 0.004, 0.007, -0.023)], 12)
		var thumb := _ellipsoid(arm.hand, skin, Vector3(-side * 0.031, 0.049, -0.011), Vector3(0.030, 0.066, 0.036))
		thumb.rotation.z = side * -0.33
		if side == 1:
			_loft(arm.hand, rubber, [
				Vector4(-0.020, 0.030, 0.027, 0.0),
				Vector4(-0.007, 0.030, 0.027, 0.0)], 12)
		_arms.append(arm)
	var contact_plane := PlaneMesh.new()
	contact_plane.size = Vector2(0.62, 1.58)
	_shadow_ink = ShaderMaterial.new()
	_shadow_ink.shader = CONTACT_SHADOW
	_shadow = _part(self, contact_plane, _shadow_ink)
	_shadow.name = "BoardContactShadow"
	_shadow.top_level = true
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.hide()
	_build_dust()
	reset_pose()

func reset_pose() -> void:
	_steer = 0.0
	_tuck = 0.0
	_slide = 0.0
	_spin = 0.0
	_time = 0.0
	_crest_age = 0.0
	_crest_load = 0.0
	_unload = 0.0
	_landing_age = -1.0
	_landing_strength = 0.0
	landing_compression_m = 0.0
	landing_rebound_m = 0.0
	_rock_age = -1.0
	_rock_side = 0.0
	_was_falling = false
	_rock_first_frame = false
	_strike_visuals.hide()
	_shadow.hide()
	for emitter in _dust:
		emitter.restart()
		emitter.emitting = false
		emitter.hide()
	_impact_dust.emitting = false
	_impact_dust.hide()
	_pebbles.emitting = false
	_pebbles.hide()
	update_pose(0.0, 0.0, 0.0, 0.0, 0.0, false, -1.0, 0.0)

func land(strength: float) -> void:
	_landing_strength = strength
	_landing_age = 0.0

func rock_kick(lateral_impact: float) -> void:
	_rock_age = 0.0
	_rock_side = lateral_impact
	_rock_first_frame = true
	var strike := global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.08, -0.41))
	_strike_visuals.global_transform = strike
	_strike_visuals.show()
	_strike_visuals.reset_physics_interpolation()
	_impact_dust.global_transform = strike
	_pebbles.global_transform = strike
	_impact_dust.direction = Vector3(lateral_impact * 0.36, 0.74, 0.55).normalized()
	_pebbles.direction = Vector3(lateral_impact * 0.48, 0.86, 0.31).normalized()
	_impact_dust.show()
	_pebbles.show()
	_impact_dust.restart()
	_impact_dust.emitting = true
	_pebbles.restart()
	_pebbles.emitting = true

func set_contact_shadow(surface: Transform3D, height: float) -> void:
	var was_visible := _shadow.visible
	_shadow.visible = height >= 0.0 and height < 3.4
	if not _shadow.visible:
		return
	var spread := smoothstep(0.0, 1.8, height)
	_shadow_ink.set_shader_parameter("strength", 0.66 * exp(-height * 2.65) * (1.0 - smoothstep(2.4, 3.4, height)))
	_shadow_ink.set_shader_parameter("softness", spread)
	var footprint := Vector3(1.0 + spread * 0.78, 1.0, 1.0 + spread * 0.35)
	_shadow.global_transform = surface.rotated_local(Vector3.UP, _board.rotation.y).scaled_local(footprint)
	if not was_visible:
		_shadow.reset_physics_interpolation()

func get_fall_focus() -> Vector3:
	var athlete := _body.get_global_transform_interpolated() * Vector3(0.0, 0.85, 0.0)
	var deck := _board.get_global_transform_interpolated().origin
	return athlete.lerp(deck, 0.50)

func get_framing_points() -> PackedVector3Array:
	var points := PackedVector3Array()
	var anchors: Array[Node3D] = [_head, _shorts]
	var extents: Array[Vector3] = [Vector3(0.13, 0.15, 0.13), Vector3(0.21, 0.18, 0.17)]
	for arm in _arms:
		anchors.append(arm.hand)
		extents.append(Vector3(0.09, 0.13, 0.09))
		anchors.append(arm.upper)
		extents.append(Vector3(0.10, 0.08, 0.10))
		anchors.append(arm.lower)
		extents.append(Vector3(0.07, 0.07, 0.07))
	for leg in _legs:
		anchors.append(leg.shoe)
		extents.append(Vector3(0.08, 0.15, 0.17))
		anchors.append(leg.shin)
		extents.append(Vector3(0.075, 0.065, 0.075))
	for i in anchors.size():
		var frame := anchors[i].get_global_transform_interpolated()
		for side_x in [-1.0, 1.0]:
			for side_y in [-1.0, 1.0]:
				for side_z in [-1.0, 1.0]:
					points.append(frame.origin + frame.basis.orthonormalized() * (extents[i] * Vector3(side_x, side_y, side_z)))
	var deck_frame := _board.get_global_transform_interpolated()
	for side_x in [-1.0, 1.0]:
		for side_y in [0.0, 1.0]:
			for side_z in [-1.0, 1.0]:
				points.append(deck_frame * Vector3(0.18 * side_x, 0.17 * side_y, 0.69 * side_z))
	return points

func update_pose(delta: float, speed_mps: float, steer: float, tuck: float, slide: float, airtime: bool,
		fall_time: float, edge_danger: float, fall_side: int = 1, apex_yaw: float = 0.0, crest_load: float = 0.0) -> void:
	var response := 1.0 - exp(-delta * 13.0)
	_steer = lerpf(_steer, steer, response)
	_tuck = lerpf(_tuck, tuck, response)
	_slide = lerpf(_slide, slide, response)
	_time += delta
	if _rock_age >= 0.0:
		_rock_age += delta
	var rock_punch := exp(-_rock_age * 7.0) if _rock_age >= 0.0 else 0.0
	var falling := fall_time >= 0.0
	var fall := maxf(fall_time, 0.0)
	var release := float(falling)
	var launch := float(falling)
	if airtime:
		_crest_age += delta
	else:
		_crest_age = 0.0
	if airtime or falling or _landing_age >= 0.36:
		_landing_age = -1.0
	elif _landing_age >= 0.0:
		_landing_age += delta
	_unload = move_toward(_unload, float(airtime), delta * (10.5 if airtime else 7.6))
	if airtime and rock_punch > 0.0:
		_unload = maxf(_unload, rock_punch * 0.86)
	_crest_load = lerpf(_crest_load, crest_load, 1.0 - exp(-delta * 21.0))
	var compression := smoothstep(0.0, 0.036, _landing_age) * (1.0 - smoothstep(0.055, 0.16, _landing_age))
	var rebound := smoothstep(0.12, 0.193, _landing_age) * (1.0 - smoothstep(0.221, 0.35, _landing_age))
	landing_compression_m = compression * lerpf(0.018, 0.18, _landing_strength)
	landing_rebound_m = rebound * lerpf(0.004, 0.045, _landing_strength)
	var planted := (1.0 - _unload) * (1.0 - launch)
	var crouch := _tuck * planted
	var turn := _steer * (1.0 - 0.78 * _unload) * (1.0 - launch)
	var carve_load := smoothstep(0.06, 0.87, absf(turn))
	var crest_compression := _crest_load * planted
	var slide_load := _slide * planted
	var slide_twist := slide_load * (-1.0 if _steer < -0.08 else 1.0)
	_spin = fposmod(_spin + speed_mps * (1.0 - 0.73 * release) * delta / WHEEL_RADIUS, TAU)
	for i in _wheels.size():
		_wheels[i].rotation.y = _spin if i % 2 == 0 else -_spin

	var nose_lift := _unload * lerpf(0.31, -0.09, smoothstep(0.17, 0.79, _crest_age)) + rock_punch * 0.54
	nose_lift += landing_rebound_m * 0.16 - landing_compression_m * 0.045
	var board_yaw := turn * -0.069 + slide_twist * -0.48 - _unload * 0.17
	var board_lean := -turn * 0.31 - slide_twist * 0.10 + rock_punch * _rock_side * 0.27
	_board.rotation = Vector3(nose_lift + launch * 0.38 + fall * 5.5,
		board_yaw + fall_side * (launch * 0.53 + fall * 2.2),
		board_lean - fall_side * (launch * 0.43 + fall * 3.55))
	var wheel_lift := absf(sin(board_lean)) * 0.153 * (1.0 - _unload)
	var deck_spring := landing_rebound_m * 0.12 - landing_compression_m * 0.055
	_board.position = Vector3(0.0, wheel_lift + rock_punch * sin(nose_lift) * 0.43 + deck_spring,
		rock_punch * (1.0 - cos(nose_lift)) * 0.43).lerp(
		Vector3(fall_side * (0.94 + 0.28 * (1.0 - exp(-fall * 1.6))),
			-0.34 - 0.48 * (1.0 - exp(-fall * 1.9)), 0.14 - 0.24 * sin(fall * 1.1)), release)

	var pivot := Vector3(0.0, 0.69, 0.0)
	_body.rotation = Vector3(-launch * 0.45 + fall * 1.42, fall_side * (launch * 0.10 + fall * 0.68),
		-fall_side * (launch * 0.15 + fall * 1.63))
	_body.position = pivot - _body.basis * pivot + Vector3(fall_side * launch * 0.10, launch * 0.09, 0.0)
	var hip_yaw := -0.91 + slide_twist * -0.59 - turn * 0.54
	var shoulder_yaw := -0.85 + slide_twist * -0.41 + turn * 1.38 + _unload * 0.31
	hip_yaw = lerpf(hip_yaw, -0.10, launch)
	shoulder_yaw = lerpf(shoulder_yaw, 0.08, launch)
	var stance_side := Vector3.RIGHT.rotated(Vector3.UP, hip_yaw)
	var shoulder_side := Vector3.RIGHT.rotated(Vector3.UP, shoulder_yaw).rotated(Vector3.FORWARD, turn * 0.79)
	var facing := Vector3.FORWARD.rotated(Vector3.UP, shoulder_yaw)
	var bounce := sin(_time * (7.0 + speed_mps * 0.15)) * minf(speed_mps * 0.00020, 0.007)
	var hips := Vector3(0.013 + turn * 0.43, 0.725 - crouch * 0.166 - slide_load * 0.10
		- carve_load * 0.152 - crest_compression * 0.105 - landing_compression_m + landing_rebound_m + bounce * planted,
		0.041 + crouch * 0.093 - carve_load * 0.079 + crest_compression * 0.05)
	hips += Vector3(-0.018, 0.203, 0.002) * _unload
	hips.y += rock_punch * 0.42
	hips = hips.lerp(Vector3(0.0, 0.792, 0.014), launch)
	var spine := Vector3(0.017 + turn * 0.44 - _unload * 0.055,
		0.388 - crouch * 0.14 - carve_load * 0.11 - crest_compression * 0.058 - landing_compression_m * 0.29,
		-0.153 - crouch * 0.29 - carve_load * 0.15 - crest_compression * 0.06
		+ _unload * 0.08 + launch * 0.14 + rock_punch * 0.13)
	var shoulders := hips + spine.limit_length(0.56)
	_shorts.transform = Transform3D(Basis(Vector3.UP, hip_yaw) * Basis(Vector3.FORWARD, turn * 0.40), hips)
	_aim(_shirt, hips + Vector3(0.0, 0.017, 0.0), shoulders, shoulder_side)
	var chest := _shirt.basis.orthonormalized()
	var neck_base := shoulders + chest.y * -0.019 + facing * 0.022
	var head_at := neck_base + Vector3(turn * 0.095, 0.136 - crouch * 0.040 - carve_load * 0.018,
		-0.027 - crouch * 0.056)
	_aim(_neck, neck_base, head_at, shoulder_side)
	var gaze := -0.28 - turn * 0.41 - apex_yaw * 0.72 * (1.0 - launch) + sin(fall * 5.1) * launch * 0.44
	_head.transform = Transform3D(Basis.from_euler(Vector3(-0.045 - crouch * 0.17 + launch * 0.32,
		gaze, -turn * 0.18)), head_at)
	var stream := smoothstep(10.0, 46.0, speed_mps) * (0.52 + 0.48 * crouch)
	_pony.rotation = Vector3(-0.07 - stream * 0.98 + sin(_time * 21.0) * (0.085 + stream * 0.08),
		sin(_time * 14.0) * 0.15 - turn * 0.23, sin(_time * 17.3) * (0.10 + launch * 0.44))
	for material in _cloth:
		material.set_shader_parameter("wind", maxf(stream, launch))
		material.set_shader_parameter("wind_time", _time)

	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var leg := _legs[i]
		var foot_z := -0.331 if i == 0 else 0.299
		var foot_x := -0.012 if i == 0 else 0.019
		var deck_point := Vector3(foot_x, DECK_HEIGHT + 0.004, foot_z)
		if i == 1:
			deck_point += Vector3(0.17, 0.135, 0.029) * _unload
		else:
			deck_point += Vector3(-0.12, 0.033, -0.045) * _unload
		var foot_yaw := -1.02 if i == 0 else -1.41
		leg.shoe.transform = _board.transform * Transform3D(Basis(Vector3.UP, foot_yaw), deck_point)
		if falling:
			var kick := sin(fall * 6.7 + side * 1.25)
			var free_foot := Vector3(-0.35, 0.11, -0.22) if i == 0 else Vector3(0.40, 0.18, 0.27)
			free_foot += Vector3(side * kick * 0.025, (0.5 + 0.5 * kick) * 0.04, cos(fall * 5.9 + side) * 0.035)
			leg.shoe.position = free_foot
			leg.shoe.basis = Basis.from_euler(Vector3(side * 0.46 + kick * 0.34,
				foot_yaw + side * 0.62, side * 0.28 + kick * 0.20))
		var hip := hips + stance_side * (0.087 * side)
		var ankle := leg.shoe.transform * Vector3(0.0, 0.080, 0.036)
		if airtime and not falling:
			var span := 0.701 if i == 0 else 0.697
			var planar_span := Vector2(ankle.x - hip.x, ankle.z - hip.z).length_squared()
			var ankle_height := hip.y - sqrt(span * span - planar_span)
			leg.shoe.position.y += (ankle_height - ankle.y) * _unload
			ankle = leg.shoe.transform * Vector3(0.0, 0.080, 0.036)
		var knee_pole := (facing + stance_side * side * (0.32 + carve_load * 0.20 + _unload * 0.22)
			+ Vector3.RIGHT * turn * 0.46 + Vector3.DOWN * 0.33).normalized()
		var knee := _joint(hip, ankle, knee_pole, THIGH, SHIN)
		_aim(leg.shorts, hip, knee, stance_side)
		_aim(leg.thigh, hip, knee, stance_side)
		_aim(leg.shin, knee, ankle, stance_side)
		var arm := _arms[i]
		var shoulder := shoulders + chest.x * (0.151 * side) - chest.y * 0.039
		var inside := smoothstep(0.08, 0.83, turn * side)
		var outside := smoothstep(0.10, 0.82, -turn * side)
		var steady := Vector3(side * (0.23 + edge_danger * 0.12), -0.22 + edge_danger * 0.071, side * 0.185)
		var tucked := Vector3(side * 0.043, -0.166, 0.24 + side * 0.072)
		var braced := steady + Vector3(side * 0.12, -0.105, slide_twist * side * 0.145)
		var reach := steady.lerp(tucked, crouch).lerp(braced, slide_load * 0.87)
		reach = reach.lerp(Vector3(side * 0.18, -0.29, -0.145), inside)
		reach = reach.lerp(Vector3(side * 0.43, 0.168, side * 0.12), outside)
		var crest_reach := Vector3(-0.29, 0.36, -0.22) if i == 0 else Vector3(0.46, -0.09, 0.18)
		reach = reach.lerp(crest_reach, _unload)
		var lead := side * fall_side
		var flail := Vector3(side * (0.47 + sin(fall * 7.9 + side * 1.9) * 0.055),
			lead * 0.31 + sin(fall * 8.9 + side * 2.4) * 0.13,
			-lead * 0.22 + cos(fall * 7.1 - side) * 0.16)
		var departure_flail := Vector3(side * 0.31, lead * 0.46, -lead * 0.16)
		flail = flail.lerp(departure_flail, 1.0 - smoothstep(0.20, 0.48, fall))
		reach = reach.lerp(flail, launch)
		var wrist := shoulder + reach.limit_length(UPPER_ARM + FOREARM - 0.011)
		var elbow_pole := Vector3(side * (0.56 - crouch * 0.43 + outside * 0.19),
			-0.68 + launch * 0.42 + outside * 0.68, 0.26 + crouch * 0.49)
		var elbow := _joint(shoulder, wrist, elbow_pole, UPPER_ARM, FOREARM)
		_aim(arm.sleeve, shoulder, elbow, chest.x)
		_aim(arm.upper, shoulder, elbow, chest.x)
		_aim(arm.lower, elbow, wrist, chest.x)
		_aim(arm.hand, wrist, wrist + (wrist - elbow).normalized(), chest.x)
	for i in _dust.size():
		var emitter := _dust[i]
		emitter.emitting = not falling and not airtime and _slide > 0.24 and speed_mps > 7.0
		if emitter.emitting:
			emitter.show()
			var side := -1.0 if i == 0 else 1.0
			emitter.position = _board.transform * Vector3(side * 0.131, 0.098, 0.47)
			emitter.initial_velocity_min = speed_mps * 0.58
			emitter.initial_velocity_max = speed_mps * 0.73
	if _rock_age >= 0.0:
		_strike_visuals.visible = _rock_age < 0.24
		_impact_ink.set_shader_parameter("opacity", 1.0 - smoothstep(0.06, 0.24, _rock_age))
		_impact_wedge.scale = Vector3(1.0 + _rock_age * 2.8, 1.0, 1.0 + _rock_age * 3.2)
		for i in _impact_chips.size():
			var side := -1.0 if i % 2 == 0 else 1.0
			var speed := 2.5 + i * 0.63
			_impact_chips[i].position = Vector3(side * (0.08 + _rock_age * speed),
				0.08 + _rock_age * (3.8 + i * 0.41) - 4.905 * _rock_age * _rock_age,
				0.15 + _rock_age * (2.3 + i * 0.46))
			_impact_chips[i].rotation = Vector3(i * 0.83, _rock_age * speed * 6.2, i * 0.47)
	if (falling and not _was_falling) or _rock_first_frame:
		reset_physics_interpolation()
	_rock_first_frame = false
	_was_falling = falling

func _build_head(skin: Material, ear: Material, hair: Material, hair_light: Material, red: Material) -> void:
	_loft(_head, skin, [
		Vector4(-0.104, 0.030, 0.043, -0.020),
		Vector4(-0.087, 0.054, 0.061, -0.020),
		Vector4(-0.059, 0.072, 0.072, -0.010),
		Vector4(-0.020, 0.085, 0.076, -0.001),
		Vector4(0.027, 0.087, 0.085, 0.004),
		Vector4(0.067, 0.083, 0.081, 0.007),
		Vector4(0.098, 0.065, 0.068, 0.007),
		Vector4(0.119, 0.031, 0.040, 0.005),
		Vector4(0.124, 0.004, 0.009, 0.004)], 18)
	_loft(_head, hair, [
		Vector4(0.002, 0.078, 0.077, 0.010),
		Vector4(0.039, 0.095, 0.093, 0.008),
		Vector4(0.075, 0.096, 0.093, 0.006),
		Vector4(0.109, 0.079, 0.079, 0.010),
		Vector4(0.132, 0.052, 0.054, 0.006),
		Vector4(0.142, 0.009, 0.014, 0.003)], 22, 0.057)
	var quiff := _ellipsoid(_head, hair_light, Vector3(-0.026, 0.089, -0.042), Vector3(0.120, 0.077, 0.099))
	quiff.rotation.z = 0.31
	var temple_hair := _ellipsoid(_head, hair, Vector3(0.040, 0.070, -0.048), Vector3(0.088, 0.072, 0.089))
	temple_hair.rotation.z = -0.53
	var nose := _ellipsoid(_head, skin, Vector3(0.00, -0.023, -0.075), Vector3(0.042, 0.050, 0.050))
	nose.rotation.x = -0.21
	for side: int in [-1, 1]:
		var outer_ear := _ellipsoid(_head, skin, Vector3(side * 0.083, -0.022, 0.017), Vector3(0.040, 0.058, 0.042))
		outer_ear.rotation.z = side * -0.29
		_ellipsoid(_head, ear, Vector3(side * 0.097, -0.021, 0.008), Vector3(0.014, 0.034, 0.022))
		_ellipsoid(_head, hair, Vector3(side * 0.038, 0.007, -0.077), Vector3(0.029, 0.010, 0.009))
		_ellipsoid(_head, hair, Vector3(side * 0.036, -0.005, -0.079), Vector3(0.016, 0.010, 0.008))
	_pony = Node3D.new()
	_pony.position = Vector3(0.003, -0.013, 0.088)
	_head.add_child(_pony)
	_ellipsoid(_pony, red, Vector3(0.0, -0.007, 0.021), Vector3(0.052, 0.045, 0.059))
	_loft(_pony, hair, [
		Vector4(-0.151, 0.004, 0.005, 0.063),
		Vector4(-0.130, 0.016, 0.021, 0.052),
		Vector4(-0.091, 0.026, 0.023, 0.047),
		Vector4(-0.052, 0.033, 0.030, 0.050),
		Vector4(-0.010, 0.031, 0.026, 0.040),
		Vector4(0.015, 0.017, 0.017, 0.029)], 13)

func _make_shoe(sole: Material, rubber: Material, suede: Material, lace: Material, red: Material) -> Node3D:
	var shoe := Node3D.new()
	_body.add_child(shoe)
	_loft(shoe, rubber, [
		Vector4(0.0, 0.052, 0.124, -0.031),
		Vector4(0.008, 0.057, 0.127, -0.031),
		Vector4(0.015, 0.055, 0.123, -0.031)], 16)
	_loft(shoe, sole, [
		Vector4(0.009, 0.055, 0.126, -0.031),
		Vector4(0.021, 0.060, 0.129, -0.031),
		Vector4(0.038, 0.055, 0.121, -0.030)], 16)
	_loft(shoe, suede, [
		Vector4(0.032, 0.054, 0.120, -0.026),
		Vector4(0.045, 0.057, 0.119, -0.027),
		Vector4(0.059, 0.052, 0.112, -0.019),
		Vector4(0.077, 0.044, 0.086, 0.002),
		Vector4(0.093, 0.042, 0.047, 0.031),
		Vector4(0.105, 0.040, 0.037, 0.039)], 16)
	_loft(shoe, lace, [
		Vector4(0.086, 0.039, 0.044, 0.037),
		Vector4(0.122, 0.041, 0.042, 0.039),
		Vector4(0.132, 0.037, 0.039, 0.039)], 14)
	for index in 3:
		var crossing := _ellipsoid(shoe, lace, Vector3(0.0, 0.078 - index * 0.006, -0.023 - index * 0.021), Vector3(0.079 - index * 0.007, 0.009, 0.010))
		crossing.rotation.y = (-1.0 if index % 2 == 0 else 1.0) * 0.14
	_ellipsoid(shoe, red, Vector3(0.0, 0.057, 0.090), Vector3(0.036, 0.054, 0.010))
	return shoe

func _build_board() -> void:
	var grip := ShaderMaterial.new()
	grip.shader = DECK
	var vermilion := _mat(Color("#f65020"), 0.55)
	var lamination := _mat(Color("#ffd084"), 0.65)
	var bottom := _mat(Color("#ee491c"), 0.46)
	var steel := _mat(Color("#879392"), 0.36, 0.69)
	var dark_steel := _mat(Color("#242b2d"), 0.54, 0.28)
	var urethane := _mat(Color("#f1c173"), 0.62)
	var rim := _mat(Color("#e58739"), 0.61)
	_deck_surface(grip, 0.0, false)
	_deck_surface(bottom, -0.021, true)
	_deck_edge(vermilion, 0.0, -0.010)
	_deck_edge(lamination, -0.010, -0.014)
	_deck_edge(vermilion, -0.014, -0.021)
	for truck_z: float in [-0.448, 0.445]:
		var truck := _ellipsoid(_board, steel, Vector3(0, WHEEL_RADIUS, truck_z), Vector3(0.311, 0.045, 0.039))
		truck.name = "Axle"
		_ellipsoid(_board, dark_steel, Vector3(0, 0.085, truck_z - 0.011), Vector3(0.104, 0.056, 0.105))
		_ellipsoid(_board, rim, Vector3(0, 0.069, truck_z + 0.022), Vector3(0.064, 0.053, 0.052))
		for side: int in [-1, 1]:
			for bolt_z: float in [-0.036, 0.036]:
				_ellipsoid(_board, dark_steel, Vector3(side * 0.041, DECK_HEIGHT + 0.004, truck_z + bolt_z), Vector3(0.018, 0.011, 0.018))
			var axle := Node3D.new()
			axle.position = Vector3(side * 0.132, WHEEL_RADIUS, truck_z)
			axle.rotation.z = -side * PI * 0.5
			_board.add_child(axle)
			var wheel := Node3D.new()
			axle.add_child(wheel)
			_loft(wheel, urethane, [
				Vector4(-0.034, 0.037, 0.037, 0.0),
				Vector4(-0.029, 0.047, 0.047, 0.0),
				Vector4(-0.022, WHEEL_RADIUS, WHEEL_RADIUS, 0.0),
				Vector4(0.018, WHEEL_RADIUS, WHEEL_RADIUS, 0.0),
				Vector4(0.026, 0.047, 0.047, 0.0),
				Vector4(0.031, 0.037, 0.037, 0.0)], 18)
			_loft(wheel, rim, [
				Vector4(0.030, 0.037, 0.037, 0.0),
				Vector4(0.033, 0.034, 0.034, 0.0)], 18)
			_loft(wheel, dark_steel, [
				Vector4(0.032, 0.019, 0.019, 0.0),
				Vector4(0.036, 0.017, 0.017, 0.0)], 12)
			_ellipsoid(wheel, steel, Vector3(0.0, 0.038, 0.0), Vector3(0.020, 0.010, 0.020))
			for i in 3:
				var angle := i * TAU / 3.0
				_ellipsoid(wheel, dark_steel, Vector3(cos(angle) * 0.027, 0.033, sin(angle) * 0.027), Vector3(0.009, 0.005, 0.009))
			_wheels.append(wheel)

func _deck_surface(material: Material, offset: float, underside: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for station in 28:
		for column in 6:
			var a := Vector2(float(column) / 6.0, float(station) / 28.0)
			var b := Vector2(float(column + 1) / 6.0, a.y)
			var c := Vector2(a.x, float(station + 1) / 28.0)
			var d := Vector2(b.x, c.y)
			var corners := [a, c, b, b, c, d] if underside else [a, b, c, b, d, c]
			for uv: Vector2 in corners:
				surface.set_uv(uv)
				surface.add_vertex(_deck_point(uv, offset))
	surface.generate_normals()
	surface.index()
	_part(_board, surface.commit(), material)

func _deck_edge(material: Material, upper: float, lower: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [0.0, 1.0]:
		for station in 28:
			var a := Vector2(x, float(station) / 28.0)
			var b := Vector2(x, float(station + 1) / 28.0)
			var first := _deck_point(a, upper)
			var second := _deck_point(b, upper)
			var third := _deck_point(a, lower)
			var fourth := _deck_point(b, lower)
			var corners := [first, third, second, second, third, fourth] if x == 1.0 else [first, second, third, second, fourth, third]
			for point: Vector3 in corners:
				surface.add_vertex(point)
	surface.generate_normals()
	surface.index()
	_part(_board, surface.commit(), material)

func _deck_point(uv: Vector2, offset: float) -> Vector3:
	var along := uv.y * 2.0 - 1.0
	var across := uv.x * 2.0 - 1.0
	var width := 0.145 * pow(maxf(0.0001, 1.0 - pow(absf(along), 9.0)), 0.59)
	width *= 0.98 + 0.07 * sin(uv.y * TAU) + 0.06 * pow(absf(along), 2.0)
	var height := DECK_HEIGHT + 0.008 * across * across + 0.025 * pow(absf(along), 6.0)
	return Vector3(width * across, height + offset, along * DECK_HALF_LENGTH)

func _build_dust() -> void:
	var material := ShaderMaterial.new()
	material.shader = DUST
	var quad := QuadMesh.new()
	quad.size = Vector2(0.50, 0.50)
	quad.material = material
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color("#ffffff00"), Color("#ffffffa6"), Color("#ffffff3e"), Color("#ffffff00")])
	fade.offsets = PackedFloat32Array([0.0, 0.045, 0.42, 1.0])
	for side: float in [-1.0, 1.0]:
		var emitter := CPUParticles3D.new()
		emitter.position = Vector3(side * 0.13, 0.081, 0.43)
		emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emitter.emitting = false
		emitter.amount = 26
		emitter.lifetime = 0.70
		emitter.randomness = 0.42
		emitter.direction = Vector3(side * 0.23, 0.17, -1.0).normalized()
		emitter.spread = 13.0
		emitter.gravity = Vector3(0.0, 1.11, 0.0)
		emitter.scale_amount_min = 0.55
		emitter.scale_amount_max = 1.68
		emitter.color_ramp = fade
		emitter.mesh = quad
		add_child(emitter)
		_dust.append(emitter)
	_impact_dust = CPUParticles3D.new()
	_impact_dust.name = "RockDust"
	_impact_dust.position = Vector3(0.0, 0.09, -0.41)
	_impact_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_impact_dust.emitting = false
	_impact_dust.one_shot = true
	_impact_dust.explosiveness = 1.0
	_impact_dust.preprocess = 0.045
	_impact_dust.use_fixed_seed = true
	_impact_dust.seed = 6139
	_impact_dust.top_level = true
	_impact_dust.amount = 34
	_impact_dust.lifetime = 0.48
	_impact_dust.spread = 42.0
	_impact_dust.gravity = Vector3(0.0, -1.8, 0.0)
	_impact_dust.initial_velocity_min = 1.6
	_impact_dust.initial_velocity_max = 5.8
	_impact_dust.scale_amount_min = 0.20
	_impact_dust.scale_amount_max = 1.25
	_impact_dust.color_ramp = fade
	_impact_dust.mesh = quad
	add_child(_impact_dust)
	var pebble := SphereMesh.new()
	pebble.radius = 0.028
	pebble.height = 0.047
	pebble.radial_segments = 5
	pebble.rings = 2
	pebble.material = _mat(Color("#9d7959"), 0.96)
	_pebbles = CPUParticles3D.new()
	_pebbles.name = "RockChips"
	_pebbles.position = Vector3(0.0, 0.11, -0.41)
	_pebbles.emitting = false
	_pebbles.one_shot = true
	_pebbles.explosiveness = 1.0
	_pebbles.preprocess = 0.035
	_pebbles.use_fixed_seed = true
	_pebbles.seed = 2843
	_pebbles.top_level = true
	_pebbles.amount = 19
	_pebbles.lifetime = 0.66
	_pebbles.spread = 48.0
	_pebbles.gravity = Vector3(0.0, -9.81, 0.0)
	_pebbles.initial_velocity_min = 2.1
	_pebbles.initial_velocity_max = 6.3
	_pebbles.angular_velocity_min = -330.0
	_pebbles.angular_velocity_max = 330.0
	_pebbles.scale_amount_min = 0.55
	_pebbles.scale_amount_max = 1.75
	_pebbles.mesh = pebble
	add_child(_pebbles)
	_strike_visuals = Node3D.new()
	_strike_visuals.name = "RockStrike"
	_strike_visuals.top_level = true
	add_child(_strike_visuals)
	_impact_ink = ShaderMaterial.new()
	_impact_ink.shader = DUST
	_impact_ink.set_shader_parameter("surface_burst", true)
	_impact_ink.set_shader_parameter("chalk", Color("#e7bc7e"))
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	fan.set_uv(Vector2(0.5, 0.05))
	fan.add_vertex(Vector3(0.0, 0.03, -0.08))
	fan.set_uv(Vector2(0.0, 1.0))
	fan.add_vertex(Vector3(-0.78, 0.28, 1.2))
	fan.set_uv(Vector2(1.0, 1.0))
	fan.add_vertex(Vector3(0.78, 0.28, 1.2))
	_impact_wedge = _part(_strike_visuals, fan.commit(), _impact_ink)
	_impact_wedge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 6:
		var chip := _part(_strike_visuals, pebble, pebble.material)
		chip.scale = Vector3(1.15 + i * 0.16, 0.75 + i * 0.11, 0.91 + i * 0.13)
		_impact_chips.append(chip)

func _aim(part: Node3D, base: Vector3, tip: Vector3, side: Vector3) -> void:
	var height := tip - base
	var up := height.normalized()
	var across := (side - up * side.dot(up)).normalized()
	part.transform = Transform3D(Basis(across, height, across.cross(up)), base)

func _joint(base: Vector3, tip: Vector3, pole: Vector3, first: float, second: float) -> Vector3:
	var reach := tip - base
	var direction := reach.normalized()
	var distance := clampf(reach.length(), 0.02, first + second - 0.002)
	var along := (first * first + distance * distance - second * second) / (2.0 * distance)
	var perpendicular := (pole - direction * pole.dot(direction)).normalized()
	return base + direction * along + perpendicular * sqrt(maxf(0.0, first * first - along * along))

func _mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.emission_enabled = true
	material.emission = Color(color.r * 0.11 + 0.006, color.g * 0.12 + 0.010, color.b * 0.14 + 0.014)
	material.rim_enabled = true
	material.rim = 0.26
	material.rim_tint = 0.45
	return material

func _fabric(color: Color, back_print: bool = false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FABRIC
	material.set_shader_parameter("dye", color)
	material.set_shader_parameter("back_print", back_print)
	return material

func _part(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance

func _ellipsoid(parent: Node3D, material: Material, center: Vector3, size: Vector3) -> MeshInstance3D:
	var instance := _part(parent, _sphere, material)
	instance.position = center
	instance.scale = size
	return instance

func _loft(parent: Node3D, material: Material, rings: Array[Vector4], sides: int, hairline_tilt: float = 0.0) -> MeshInstance3D:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var textures := PackedVector2Array()
	var indices := PackedInt32Array()
	var stride := sides + 1
	for i in rings.size():
		var ring := rings[i]
		var blend := float(i) / float(rings.size() - 1)
		for j in stride:
			var phase := float(j) / float(sides)
			var angle := phase * TAU
			var shift := sin(angle) * hairline_tilt * pow(1.0 - blend, 2.40)
			points.append(Vector3(cos(angle) * ring.y, ring.x - shift, sin(angle) * ring.z + ring.w))
			textures.append(Vector2(phase, blend))
	for i in rings.size():
		for j in stride:
			var vertical := points[mini(i + 1, rings.size() - 1) * stride + j] - points[maxi(i - 1, 0) * stride + j]
			var horizontal := points[i * stride + (j + 1) % sides] - points[i * stride + (j - 1 + sides) % sides]
			normals.append(vertical.cross(horizontal).normalized())
			if i + 1 < rings.size() and j < sides:
				var a := i * stride + j
				indices.append_array(PackedInt32Array([a, a + 1, a + stride, a + 1, a + stride + 1, a + stride]))
	var top := (rings.size() - 1) * stride
	for j in range(1, sides - 1):
		indices.append_array(PackedInt32Array([0, j + 1, j, top, top + j, top + j + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = textures
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _part(parent, mesh, material)
