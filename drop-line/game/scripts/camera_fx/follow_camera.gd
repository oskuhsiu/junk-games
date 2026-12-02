extends Camera3D

const Rider := preload("res://scripts/rider/rider.gd")
const WIND_SHADER := preload("res://scripts/camera_fx/velocity.gdshader")
const BLUR_SHADER := preload("res://scripts/camera_fx/peripheral_blur.gdshader")
const BARREL_SHADER := preload("res://scripts/camera_fx/barrel_distortion.gdshader")
const MAX_BARREL_STRENGTH := 0.24
const BARREL_FOV_PADDING := 4.0
const MAX_FRAME_RETREAT := 2.0
const CAMERA_RADIUS := 0.32
const ROAD_SIGHTLINES := [4.0, 12.0, 25.0]

enum Mode { THRILL, CHASE, HELMET }

const MODE_NAMES: Array[String] = ["Thrill Cam", "Chase", "Helmet"]

var mode := Mode.THRILL
var impact_offset_m := Vector3.ZERO
var impact_rotation_rad := Vector3.ZERO
var _rider: Rider
var _wind: ShaderMaterial
var _blur: ShaderMaterial
var _blur_quad: MeshInstance3D
var _barrel: ShaderMaterial
var _barrel_rect: ColorRect
var _barrel_blend := 0.0
var _offset := Vector3.ZERO
var _aim := Vector3.FORWARD
var _bank := 0.0
var _bank_speed := 0.0
var _elapsed := 0.0
var _wind_time := 0.0
var _camera_room := 1.0
var _camera_lift := 0.0
var _clear_position := Vector3.ZERO
var _camera_sweep := PhysicsShapeQueryParameters3D.new()
var _road_sightline := PhysicsRayQueryParameters3D.new()
var _rock_impact := 0.0
var _wall_impact := 0.0
var _frame_retreat := 0.0
var _crest_view := 0.0
var _road_focus := Vector3.ZERO
var _road_station := -1.0
var _road_focus_age := 0.0
var _fall_heading := Vector3.FORWARD
var _takeoff_time := 0.0
var _landing_time := 0.0
var _last_takeoff_impact := 0.0
var _last_landing_impact := 0.0

func _ready() -> void:
	keep_aspect = Camera3D.KEEP_WIDTH
	near = 0.085
	far = 11000.0
	var sphere := SphereShape3D.new()
	sphere.radius = CAMERA_RADIUS
	_camera_sweep.shape = sphere
	_camera_sweep.collision_mask = Rider.Landscape.RIM_COLLISION_MASK
	_road_sightline.collision_mask = Rider.Landscape.RIM_COLLISION_MASK
	_road_sightline.hit_back_faces = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_blur = ShaderMaterial.new()
	_blur.shader = BLUR_SHADER
	_blur.render_priority = -100
	_blur_quad = MeshInstance3D.new()
	_blur_quad.mesh = quad
	_blur_quad.material_override = _blur
	_blur_quad.extra_cull_margin = 2.0
	_blur_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blur_quad)
	var layer := CanvasLayer.new()
	layer.name = "VelocityPass"
	layer.layer = 1
	add_child(layer)
	var pass_rect := ColorRect.new()
	pass_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pass_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wind = ShaderMaterial.new()
	_wind.shader = WIND_SHADER
	pass_rect.material = _wind
	layer.add_child(pass_rect)
	_barrel = ShaderMaterial.new()
	_barrel.shader = BARREL_SHADER
	_barrel_rect = ColorRect.new()
	_barrel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barrel_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_barrel_rect.material = _barrel
	_barrel_rect.hide()
	layer.add_child(_barrel_rect)

func setup(rider: Rider) -> void:
	_rider = rider
	_rider.phase_changed.connect(_on_rider_phase_changed)
	snap_to_rider()

func set_mode(next_mode: int) -> void:
	mode = posmod(next_mode, MODE_NAMES.size()) as Mode
	snap_to_rider()

func get_mode_name() -> String:
	return MODE_NAMES[mode]

func snap_to_rider() -> void:
	impact_offset_m = Vector3.ZERO
	impact_rotation_rad = Vector3.ZERO
	_takeoff_time = 0.0
	_landing_time = 0.0
	_last_takeoff_impact = 0.0
	_last_landing_impact = 0.0
	_rock_impact = 0.0
	_wall_impact = 0.0
	_frame_retreat = 0.0
	_crest_view = 0.0
	_camera_room = 1.0
	_camera_lift = 0.0
	_update_view(0.0, true)
	reset_physics_interpolation()

func rock_punch() -> void:
	_rock_impact = 1.0

func wall_punch(strength: float) -> void:
	_wall_impact = maxf(_wall_impact, strength)

func _on_rider_phase_changed(phase: StringName) -> void:
	if phase == &"freefall":
		_frame_retreat = 0.0
		_road_station = -1.0
		_road_focus_age = 0.0
		var heading := (-_rider.road_frame.basis.z * Vector3(1.0, 0.0, 1.0)).normalized()
		_fall_heading = (heading * 0.68 + heading.cross(Vector3.UP) * float(_rider.fall_side) * 0.73).normalized()
		if mode == Mode.HELMET:
			snap_to_rider()

func _physics_process(delta: float) -> void:
	if _rider.phase == Rider.Phase.FREEFALL:
		_road_focus_age -= delta
		if _road_focus_age <= 0.0:
			_select_visible_road()
			_road_focus_age = 0.12
	_update_view(delta, false)

func _update_view(delta: float, snap: bool) -> void:
	var body := _rider.global_transform
	var speed := _rider.speed_mps
	var velocity_load := smoothstep(15.0, 48.0, speed)
	var cresting := _rider.phase == Rider.Phase.CREST
	var falling := _rider.phase == Rider.Phase.FREEFALL
	var crest_goal := 1.0 if cresting and not _rider.rock_airborne else 0.0
	if _rider.phase == Rider.Phase.ROAD and _rider.course.is_crest_vista(_rider.distance_m):
		var lip := _rider.course.frame_at(_rider.distance_m + speed * 0.34)
		var roll_over := lip.basis.z.y - _rider.road_frame.basis.z.y
		crest_goal = 0.48 * velocity_load * smoothstep(0.10, 0.39, roll_over)
	_crest_view = move_toward(_crest_view, crest_goal, delta * (5.0 if crest_goal > _crest_view else 3.4))
	var fall_time := _rider.fall_time_s
	var fall := smoothstep(0.0, 0.40, fall_time)
	var forward := -_rider.road_frame.basis.z
	var right := _rider.road_frame.basis.x
	var look_distance := 8.0 + speed * 0.34
	var ahead := _rider.course.frame_at(_rider.distance_m + look_distance)
	var horizon := _rider.road_frame.origin.direction_to(ahead.origin)
	var crest_pitch := maxf(0.0, forward.y - horizon.y) * 0.36
	var road_heading := forward.lerp(horizon, 0.63)
	var grade_load := smoothstep(0.20, 0.51, -forward.y)
	var viewport_size := get_viewport().get_visible_rect().size
	var wide := smoothstep(0.75, 16.0 / 9.0, viewport_size.aspect())
	var road_look := road_heading.rotated(Vector3.UP, 0.081 - _rider.steer * 0.075)
	road_look.y -= 0.031 + crest_pitch

	var follow := forward.lerp(-body.basis.z, 0.22).normalized()
	var road_width := _rider.course.half_width_at(_rider.distance_m)
	var lane := clampf(_rider.lateral_m / road_width, -1.0, 1.0)
	var offset_goal: Vector3
	var aim_goal := road_look.normalized()
	var bank_goal := _rider.steer * 0.31 - right.y * 0.57
	var lens_goal := 82.0 + 27.0 * velocity_load + 5.0 * _rider.tuck
	match mode:
		Mode.THRILL:
			if not falling:
				var heading := Vector3(follow.x, 0.0, follow.z).normalized()
				var across := heading.cross(Vector3.UP)
				var carve := absf(_rider.steer)
				var speed_back := 1.64 + wide * 0.28 + (1.0 - _rider.tuck) * 0.10 - carve * 0.04
				var back := lerpf(1.78 + wide * 0.20, speed_back, velocity_load)
				var height := lerpf(1.88, 2.42, velocity_load) + carve * 0.08 + 0.20 * grade_load
				height += (1.0 - wide) * 0.08
				var outside := -_rider.lateral_m * 0.16 - _rider.steer * 0.16
				var crest_release := smoothstep(0.0, 0.22, _rider.airtime_s) if cresting else 0.0
				offset_goal = -heading * back + Vector3.UP * height + across * outside
				var sea_release := smoothstep(0.25, 0.50, -heading.x) * smoothstep(0.25, 0.50, -heading.z)
				var wall := _rider.course.wall_at(_rider.distance_m, 1.0)
				var crest_side := across.rotated(Vector3.UP, deg_to_rad(14.0) * sea_release) * (1.0 - 2.0 * wall)
				var crest_height := lerpf(1.95, 1.72, sea_release)
				var crest_offset := crest_side * 2.65 - heading * 0.65 + Vector3.UP * crest_height
				offset_goal = offset_goal.lerp(crest_offset, _crest_view)
				var near_road := _rider.course.frame_at(_rider.distance_m + 5.0 + speed * 0.12)
				var near_grade := _rider.road_frame.origin.direction_to(near_road.origin).y
				var grade := asin(clampf(maxf(-forward.y, -near_grade), 0.0, 1.0))
				var slope_pitch := clampf((grade - deg_to_rad(9.0)) * 0.23, 0.0, deg_to_rad(5.0))
				var pitch := deg_to_rad(lerpf(28.0, 36.0, velocity_load) + carve * 0.8 * velocity_load) + slope_pitch
				var downhill := Vector3(road_heading.x, 0.0, road_heading.z).normalized()
				downhill = downhill.rotated(Vector3.UP, -_rider.steer * 0.032)
				aim_goal = downhill * cos(pitch) + Vector3.DOWN * sin(pitch)
				var next_forward := -_rider.course.frame_at(_rider.distance_m + 14.0).basis.z
				var turn_load := Vector3(forward.x, 0.0, forward.z).signed_angle_to(Vector3(next_forward.x, 0.0, next_forward.z), Vector3.UP) * speed / 14.0
				bank_goal = clampf(_rider.steer * 0.22 + turn_load * 0.82 - right.y * 0.35, deg_to_rad(-20.0), deg_to_rad(20.0))
				bank_goal *= 1.0 - 0.5 * crest_release
				lens_goal = 96.0 + 14.0 * velocity_load + 2.0 * _rider.tuck + wide * 10.0
				lens_goal = lerpf(lens_goal - lerpf(5.5, 4.5, grade_load), 103.0, _crest_view)
		Mode.CHASE:
			offset_goal = -follow * 6.35 + Vector3.UP * (3.20 + 0.28 * grade_load) + right * (0.8 - _rider.lateral_m * 0.23)
			aim_goal = (road_look + Vector3.DOWN * 0.116).normalized()
			bank_goal *= 0.48
			lens_goal = 77.0 + 16.0 * velocity_load
		Mode.HELMET:
			offset_goal = -body.basis.z * 0.32 + Vector3.UP * (lerpf(1.26, 0.95, _rider.tuck) + 0.18 * grade_load)
			aim_goal = (road_look + Vector3.DOWN * 0.005).normalized()
			bank_goal *= 1.12
			lens_goal += 3.0

	if cresting:
		offset_goal.y += 0.13
		if mode != Mode.THRILL:
			aim_goal = (aim_goal + Vector3.DOWN * 0.075).normalized()

	if mode != Mode.HELMET and not falling:
		var side := signf(lane)
		if _rider.course.wall_at(_rider.distance_m, side) < 0.72:
			var edge := _rider.course.edge_at(_rider.distance_m, side)
			var leaving := smoothstep(0.68, 0.98, absf(_rider.lateral_m) / edge)
			leaving *= smoothstep(0.42, 0.88, _rider.steer * side)
			offset_goal += right * side * leaving * (0.32 if mode == Mode.THRILL else 1.05)

	if falling:
		var swing := smoothstep(0.03, 0.23, fall_time)
		var deep := smoothstep(0.32, 2.70, fall_time)
		if _road_station >= 0.0:
			var toward_road := (_road_focus - body.origin) * Vector3(1.0, 0.0, 1.0)
			var side := float(_rider.fall_side)
			var broadside := toward_road.normalized().rotated(Vector3.UP, deg_to_rad(-48.0) * side)
			if broadside.dot(right) * side > 0.35:
				_fall_heading = _fall_heading.slerp(broadside, 1.0 - exp(-delta * 2.5)).normalized()
		var radius := lerpf(3.15, 3.55, swing)
		var dive_height := lerpf(2.36, 2.48, deep)
		offset_goal = -_fall_heading * radius + Vector3.UP * dive_height
		var dive_bank := float(_rider.fall_side) * (0.018 + 0.009 * sin(fall_time * 2.65))
		bank_goal = lerpf(bank_goal, dive_bank, fall)
		lens_goal = lerpf(lens_goal, lerpf(106.0, 102.0, deep), 0.52 + 0.48 * fall)

	_rock_impact = move_toward(_rock_impact, 0.0, delta * 5.5)
	offset_goal.y += sin(_rock_impact * PI) * 0.17
	lens_goal += _rock_impact * 2.8
	var barrel_goal := 0.0
	if mode == Mode.THRILL and not falling:
		barrel_goal = smoothstep(23.0, 46.0, speed) * (1.0 - smoothstep(0.0, 0.75, _crest_view))
	lens_goal += BARREL_FOV_PADDING * barrel_goal
	var aspect_scale := sqrt(clampf(viewport_size.aspect() / (16.0 / 9.0), 0.34, 1.0))
	lens_goal = rad_to_deg(2.0 * atan(tan(deg_to_rad(lens_goal * 0.5)) * aspect_scale))
	if viewport_size.aspect() < 1.0:
		var portrait_limit := rad_to_deg(2.0 * atan(tan(deg_to_rad(60.0)) * viewport_size.aspect()))
		lens_goal = minf(lens_goal, portrait_limit)
	var lens_ease := 1.0 - exp(-delta * 7.0)

	_elapsed += delta
	var ease := 1.0 - exp(-delta * (22.0 if falling else 13.0))
	if snap:
		_offset = offset_goal
		_bank = bank_goal
		_bank_speed = 0.0
		fov = lens_goal
		_barrel_blend = barrel_goal
	else:
		_offset = _offset.lerp(offset_goal, ease)
		var tick := minf(delta, 0.03125)
		_bank_speed += ((bank_goal - _bank) * 158.0 - _bank_speed * 20.0) * tick
		_bank += _bank_speed * tick
		fov = lerpf(fov, lens_goal, lens_ease)
		_barrel_blend = lerpf(_barrel_blend, barrel_goal, lens_ease)

	var buzz := velocity_load * (0.014 if mode == Mode.CHASE else 0.024) * (1.0 - fall * 0.58)
	var ripple := Vector3(sin(_elapsed * 26.0) * 0.34 + sin(_elapsed * 53.0) * 0.28,
		sin(_elapsed * 41.0) * 0.64 + sin(_elapsed * 23.0) * 0.28, sin(_elapsed * 36.0) * 0.17)
	var eye := body.origin + _offset + ripple * buzz
	if mode == Mode.THRILL and _crest_view > 0.0 and not falling:
		var crest_subject := _rider.model.get_fall_focus()
		aim_goal = aim_goal.slerp(eye.direction_to(crest_subject), _crest_view).normalized()
	if falling:
		aim_goal = _fall_aim(eye, fall_time)
	_aim = aim_goal if snap else _aim.slerp(aim_goal, ease).normalized()
	global_transform = Transform3D(Basis.looking_at(_aim, Vector3.UP).rotated(_aim, _bank), eye)
	_update_projection(falling, fall, ease, grade_load, wide)
	if mode == Mode.THRILL or falling:
		_frame_subject(_rider.model.get_framing_points(), delta, falling)
	_update_impacts(delta, falling)
	global_basis *= Basis.from_euler(impact_rotation_rad)
	global_position += global_basis * impact_offset_m
	global_position = _clear_camera(body.origin, global_position, delta)
	var show_rider := mode != Mode.HELMET or falling
	if get_cull_mask_value(2) != show_rider:
		set_cull_mask_value(2, show_rider)

	var effect_pace := smoothstep(27.0, 46.0, speed)
	var plunge := fall * smoothstep(9.0, 42.0, -_rider.velocity.y)
	var road_focus := Vector2(0.5 + _rider.steer * 0.052, 0.44)
	if not falling:
		var road_uv := unproject_position(ahead.origin) / get_viewport().get_visible_rect().size
		road_focus = road_uv.clamp(Vector2(0.28, 0.24), Vector2(0.72, 0.64))
	var focus := road_focus.lerp(Vector2(0.5, 0.60 + plunge * 0.025), fall)
	_wind_time += delta * (0.69 + effect_pace * 1.42 + fall * 0.54 + plunge * 0.79)
	_wind.set_shader_parameter("pace", effect_pace)
	_wind.set_shader_parameter("tuck", _rider.tuck)
	_wind.set_shader_parameter("drop", fall * (0.76 + plunge * 0.24))
	_wind.set_shader_parameter("phase_time", _wind_time)
	_wind.set_shader_parameter("focus", focus)
	var foreground_pace := effect_pace * (1.0 - fall * 0.86)
	_blur_quad.visible = foreground_pace > 0.012
	_blur.set_shader_parameter("pace", foreground_pace)
	_blur.set_shader_parameter("focus", focus)
	_barrel_rect.visible = _barrel_blend > 0.001
	_barrel.set_shader_parameter("strength", MAX_BARREL_STRENGTH * _barrel_blend)

func _update_projection(falling: bool, fall: float, ease: float, grade_load: float, wide: float) -> void:
	if mode == Mode.CHASE or (falling and (mode == Mode.HELMET or fall >= 1.0 or projection == PROJECTION_PERSPECTIVE)):
		if projection != PROJECTION_PERSPECTIVE:
			keep_aspect = Camera3D.KEEP_WIDTH
			set_perspective(fov, near, far)
		return
	if projection != PROJECTION_FRUSTUM:
		keep_aspect = Camera3D.KEEP_HEIGHT
	var viewport := get_viewport().get_visible_rect().size
	var half_width := near * tan(deg_to_rad(fov * 0.5))
	var half_height := half_width * viewport.y / viewport.x
	var shift := frustum_offset.y * (1.0 - ease)
	if not falling:
		var horizontal := Vector3(_aim.x, 0.0, _aim.z).normalized()
		var horizon_view := global_basis.inverse() * horizontal
		var horizon_height := horizon_view.y * near / -horizon_view.z
		var helmet_high := lerpf(0.19, 0.125, wide)
		var helmet_steep := lerpf(0.10, 0.012, wide)
		var horizon_row := lerpf(helmet_high, helmet_steep, grade_load)
		if mode == Mode.THRILL:
			var riding_row := lerpf(lerpf(0.25, 0.205, wide), lerpf(0.22, 0.165, wide), grade_load)
			horizon_row = lerpf(riding_row, lerpf(0.375, 0.265, wide), _crest_view)
		shift = horizon_height - 2.0 * half_height * (0.5 - horizon_row)
	var shift_limit := sqrt(maxf(0.0, CAMERA_RADIUS * CAMERA_RADIUS - near * near - half_width * half_width)) - half_height
	shift = clampf(shift, -shift_limit, shift_limit)
	set_frustum(half_height * 2.0, Vector2(0.0, shift), near, far)

func _clear_camera(rider_position: Vector3, eye: Vector3, delta: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var anchor := rider_position + Vector3.UP * 0.68
	anchor.y = maxf(anchor.y, _camera_floor(anchor))
	while _camera_overlaps(space, anchor):
		anchor.y += CAMERA_RADIUS
	eye.y = maxf(eye.y, _camera_floor(eye))
	var riding := _rider.phase == Rider.Phase.ROAD
	var room_limit := minf(1.0, _camera_room + delta * 2.5)
	var recovery_lift := move_toward(_camera_lift, 0.0, delta * 1.5)
	for attempt in 12:
		var lift := recovery_lift + float(attempt) * 0.32
		var motion := eye + Vector3.UP * lift - anchor
		_camera_sweep.transform.origin = anchor
		_camera_sweep.motion = motion
		var fraction := space.cast_motion(_camera_sweep)[0]
		var room := minf(room_limit, fraction if fraction == 1.0 else maxf(0.0, fraction - 0.01))
		var candidate := anchor + motion * room
		var clears_terrain := candidate.y >= _camera_floor(candidate) and not _camera_overlaps(space, candidate)
		if clears_terrain and (not riding or _road_visible(space, candidate)):
			if attempt > 0:
				var lower_lift := lift - 0.32
				for refinement in 3:
					var middle_lift := (lower_lift + lift) * 0.5
					var refined := anchor + (eye + Vector3.UP * middle_lift - anchor) * room
					if _clear_sweep(space, anchor, refined, riding):
						lift = middle_lift
						candidate = refined
					else:
						lower_lift = middle_lift
			_camera_room = room
			_camera_lift = lift
			return _steady_camera(space, anchor, candidate, delta, riding)
		if not clears_terrain:
			room_limit = room * 0.55
	while _camera_overlaps(space, anchor) or (riding and not _road_visible(space, anchor)):
		anchor.y += CAMERA_RADIUS
	_camera_room = 0.0
	_camera_lift = maxf(recovery_lift, anchor.y - rider_position.y - 0.68)
	return _steady_camera(space, anchor, anchor, delta, riding)

func _steady_camera(space: PhysicsDirectSpaceState3D, anchor: Vector3, candidate: Vector3, delta: float, riding: bool) -> Vector3:
	if delta > 0.0 and _clear_position.distance_to(candidate) > delta * 72.0:
		var eased := _clear_position.move_toward(candidate, delta * 72.0)
		if _clear_sweep(space, anchor, eased, riding):
			candidate = eased
		else:
			var forward := -_rider.road_frame.basis.z
			var right := _rider.road_frame.basis.x
			for direction: Vector3 in [anchor - _clear_position, forward, right, -right, Vector3.UP, forward + Vector3.UP, right + Vector3.UP, -right + Vector3.UP]:
				var alternative := _clear_position + direction.normalized() * delta * 72.0
				if _clear_sweep(space, anchor, alternative, riding):
					candidate = alternative
					break
	_clear_position = candidate
	return candidate

func _clear_sweep(space: PhysicsDirectSpaceState3D, anchor: Vector3, eye: Vector3, riding: bool) -> bool:
	_camera_sweep.transform.origin = anchor
	_camera_sweep.motion = eye - anchor
	return space.cast_motion(_camera_sweep)[0] == 1.0 and eye.y >= _camera_floor(eye) and not _camera_overlaps(space, eye) and (not riding or _road_visible(space, eye))

func _camera_floor(point: Vector3) -> float:
	return _rider.landscape.height_at(point.x, point.z) + CAMERA_RADIUS + 0.08

func _camera_overlaps(space: PhysicsDirectSpaceState3D, point: Vector3) -> bool:
	_camera_sweep.transform.origin = point
	_camera_sweep.motion = Vector3.ZERO
	return not space.intersect_shape(_camera_sweep, 1).is_empty()

func _road_visible(space: PhysicsDirectSpaceState3D, eye: Vector3) -> bool:
	_road_sightline.from = eye
	for distance: float in ROAD_SIGHTLINES:
		var road := _rider.course.frame_at(_rider.distance_m + distance)
		_road_sightline.to = road.origin + road.basis.y * 0.20
		if not space.intersect_ray(_road_sightline).is_empty():
			return false
	return true

func _update_impacts(delta: float, falling: bool) -> void:
	var takeoff := _rider.takeoff_impact
	var landing := _rider.landing_impact
	if takeoff > _last_takeoff_impact:
		_takeoff_time = 0.0
	if landing > _last_landing_impact:
		_landing_time = 0.0
	_takeoff_time += delta
	_landing_time += delta
	_last_takeoff_impact = takeoff
	_last_landing_impact = landing
	var shake_scale := 0.65 if mode == Mode.CHASE else 1.0
	if falling:
		shake_scale *= 0.25
	var launch_shake := sin(_takeoff_time * 91.0) * takeoff
	var landing_shake := sin(_landing_time * 103.0) * landing
	var landing_sink := maxf(landing * 0.095, _rider.model.landing_compression_m * 0.86)
	var landing_spring := _rider.model.landing_rebound_m * 0.55
	var wall_shake := _wall_impact * sin(_elapsed * 83.0) if falling else 0.0
	_wall_impact = move_toward(_wall_impact, 0.0, delta * 5.5)
	var wobble := _rider.landing_wobble
	impact_offset_m = Vector3(
		launch_shake * 0.025 + landing_shake * 0.034,
		takeoff * 0.055 - landing_sink + landing_spring + landing_shake * 0.024,
		launch_shake * 0.012 + landing * 0.025) * shake_scale
	impact_offset_m.x += wall_shake * 0.024
	impact_rotation_rad = Vector3(
		takeoff * 0.020 - landing * 0.036 + launch_shake * 0.010 + landing_shake * 0.014,
		launch_shake * 0.009 + landing_shake * 0.011 + wobble * 0.012,
		launch_shake * 0.012 + landing_shake * 0.016 + wobble * 0.045) * shake_scale
	impact_rotation_rad.z += wall_shake * 0.017

func _fall_aim(eye: Vector3, fall_time: float) -> Vector3:
	var subject := eye.direction_to(_rider.model.get_fall_focus())
	if _road_station < 0.0:
		return subject
	var lip := eye.direction_to(_road_focus)
	var separation := acos(clampf(subject.dot(lip), -1.0, 1.0))
	var reveal := smoothstep(0.02, 0.24, fall_time) * (1.0 - smoothstep(1.9, 2.5, separation))
	var tangent_x := tan(deg_to_rad(fov * 0.5))
	var viewport := get_viewport().get_visible_rect().size
	var tangent_y := tangent_x * viewport.y / viewport.x
	var horizontal := Vector3(lip.x, 0.0, lip.z).normalized().rotated(Vector3.UP, -_rider.fall_side * atan(0.64 * tangent_x))
	var subject_horizontal := Vector3(subject.x, 0.0, subject.z).normalized()
	var yaw_separation := acos(clampf(subject_horizontal.dot(horizontal), -1.0, 1.0))
	horizontal = subject_horizontal.slerp(horizontal, minf(1.0, deg_to_rad(30.0) / maxf(yaw_separation, 0.001))).normalized()
	var road_pitch := atan2(lip.y, horizontal.dot(lip))
	var subject_pitch := atan2(subject.y, horizontal.dot(subject))
	var pitch := clampf(road_pitch - atan(0.48 * tangent_y), subject_pitch - deg_to_rad(10.0), subject_pitch + deg_to_rad(10.0))
	var composed := horizontal * cos(pitch) + Vector3.UP * sin(pitch)
	return subject.slerp(composed, reveal).normalized()

func _select_visible_road() -> void:
	var eye := _rider.global_position + _offset
	var subject := _rider.model.get_fall_focus()
	var view := Basis.looking_at(eye.direction_to(subject), Vector3.UP)
	var tangent_x := tan(deg_to_rad(fov * 0.5))
	var tangent_y := tangent_x * get_viewport().get_visible_rect().size.y / get_viewport().get_visible_rect().size.x
	var best_score := -INF
	var selected := -1.0
	var selected_focus := Vector3.ZERO
	var far_station := minf(_rider.distance_m + 780.0, _rider.course.length - 24.0)
	for distance in range(maxi(0, floori(_rider.distance_m - 90.0)), floori(far_station), 16):
		var road := _rider.course.frame_at(distance)
		var point := road.origin + road.basis.y * 0.08
		var ray := point - eye
		var range_squared := ray.length_squared()
		var facing := road.basis.y.dot(-ray.normalized())
		if facing < 0.10 or range_squared < 225.0 or range_squared > 1000000.0:
			continue
		var local := view.inverse() * ray
		if local.z >= -8.0:
			continue
		var uv := Vector2(0.5 + local.x / (-local.z * tangent_x * 2.0), 0.5 - local.y / (-local.z * tangent_y * 2.0))
		var prominence := (uv.x - 0.5) * -_rider.fall_side + 0.5
		if prominence < 0.10 or prominence > 1.62 or uv.y < -0.30 or uv.y > 0.58:
			continue
		var beyond := _rider.course.frame_at(distance + 24.0)
		var end_facing := beyond.basis.y.dot(eye.direction_to(beyond.origin) * -1.0)
		if end_facing < 0.08:
			continue
		var query := PhysicsRayQueryParameters3D.create(eye, point, Rider.Landscape.RIM_COLLISION_MASK)
		query.hit_back_faces = true
		var obstruction := get_world_3d().direct_space_state.intersect_ray(query)
		if not obstruction.is_empty() and eye.distance_squared_to(obstruction["position"]) < range_squared - 1.0:
			continue
		var width := _rider.course.half_width_at(distance) * 2.0
		var area := width * 24.0 * minf(facing, end_facing) / range_squared
		var score := area * 100000.0 - absf(prominence - 0.96) * 0.22 - absf(uv.y - 0.24) * 0.35
		if _road_station >= 0.0:
			score -= absf(distance - _road_station) * 0.0003
		if score > best_score:
			best_score = score
			selected = distance
			selected_focus = point.lerp(beyond.origin, 0.5)
	_road_station = selected
	_road_focus = selected_focus

func _frame_subject(points: PackedVector3Array, delta: float, falling: bool) -> void:
	var viewport := get_viewport().get_visible_rect().size
	var retreat_axis := global_basis.z
	if not falling:
		retreat_axis.y = 0.0
		retreat_axis = retreat_axis.normalized()
	var recovery := 14.0 if _crest_view > 0.60 and not falling else 1.4
	_frame_retreat = maxf(0.0, _frame_retreat - delta * recovery)
	global_position += retreat_axis * _frame_retreat
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for point in points:
		var uv := unproject_position(point) / viewport
		minimum = minimum.min(uv)
		maximum = maximum.max(uv)
	var edge := 0.105 if falling else 0.075
	var under := (Vector2(edge, edge) - minimum).max(Vector2.ZERO)
	var over := (maximum - Vector2(1.0 - edge, 0.89)).max(Vector2.ZERO)
	var excess := maxf(maxf(under.x, under.y), maxf(over.x, over.y))
	var retreat := minf(MAX_FRAME_RETREAT - _frame_retreat, minf(delta * 9.0, excess * 5.0))
	_frame_retreat += retreat
	global_position += retreat_axis * retreat
	var correction := (under - over) * smoothstep(0.9, MAX_FRAME_RETREAT, _frame_retreat)
	var pitch := clampf(correction.y * 1.7, -0.12, 0.12)
	var yaw := clampf(correction.x * 1.7, -0.12, 0.12)
	global_basis = global_basis.rotated(global_basis.x, pitch).rotated(global_basis.y, yaw)
